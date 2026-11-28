#!/usr/bin/env bash
# CLI Othello (Pure Bash - No external dependencies required)
# Controls: Arrow keys to move cursor, Enter/Space to confirm

# Stone constants
readonly EMPTY=0
readonly BLACK=1
readonly WHITE=2

# 8-direction vectors
readonly DR=(-1 -1 -1  0 0  1 1 1)
readonly DC=(-1  0  1 -1 1 -1 0 1)

# Positional evaluation weights for CPU (8x8 = 64)
readonly WEIGHTS=(
   100 -25  10   5   5  10 -25 100
   -25 -45  -2  -2  -2  -2 -45 -25
    10  -2   5   1   1   5  -2  10
     5  -2   1   0   0   1  -2   5
     5  -2   1   0   0   1  -2   5
    10  -2   5   1   1   5  -2  10
   -25 -45  -2  -2  -2  -2 -45 -25
   100 -25  10   5   5  10 -25 100
)

readonly COL_LABELS=("A" "B" "C" "D" "E" "F" "G" "H")

# oh-my-logo command configuration:
# npx oh-my-logo "Terminersi" --filled --block-font block forest
readonly LOGO_CMD_ARGS=("Terminersi" "--filled" "--block-font" "block" "forest")
CUSTOM_LOGO=""
LOGO_BANNER=""

init_logo() {
    local raw_logo=""
    local script_dir
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

    # 1. スクリプト内に直接埋め込んだロゴがあれば最優先
    if [ -n "$CUSTOM_LOGO" ]; then
        raw_logo="$CUSTOM_LOGO"
    # 2. 同階層の logo.txt があれば読み込み（--color 付きで保存したものを想定）
    elif [ -f "${script_dir}/logo.txt" ]; then
        raw_logo="$(cat "${script_dir}/logo.txt")"
    # 3. oh-my-logo が直接インストールされていれば実行
    elif command -v oh-my-logo >/dev/null 2>&1; then
        raw_logo="$(oh-my-logo "${LOGO_CMD_ARGS[@]}" --color 2>/dev/null || true)"
    # 4. npx が使えれば自動生成（初回のみ少し待機）
    elif command -v npx >/dev/null 2>&1; then
        raw_logo="$(npx --yes oh-my-logo "${LOGO_CMD_ARGS[@]}" --color 2>/dev/null || true)"
    fi

    local nl="${ESC}[K"$'\n'
    if [ -n "$raw_logo" ]; then
        LOGO_BANNER=""
        local line
        while IFS= read -r line || [ -n "$line" ]; do
            LOGO_BANNER+="${line}${RESET}${nl}"
        done <<< "$raw_logo"
    else
        LOGO_BANNER="${BOLD}==============================${RESET}${nl}"
        LOGO_BANNER+="${BOLD}          TERMINERSI          ${RESET}${nl}"
        LOGO_BANNER+="${BOLD}==============================${RESET}${nl}"
    fi
}



# ANSI Escape Codes
readonly ESC=$'\033'
readonly RESET="${ESC}[0m"
readonly BOLD="${ESC}[1m"
readonly BG_GREEN="${ESC}[42m"
readonly BG_YELLOW="${ESC}[43m"
readonly BG_BLACK="${ESC}[40m"
readonly BG_WHITE="${ESC}[107m"
readonly FG_BLACK="${ESC}[30m"
readonly FG_YELLOW="${ESC}[93m"
readonly FG_RED="${ESC}[91m"
readonly FG_CYAN="${ESC}[96m"
readonly FG_GRAY="${ESC}[90m"

# Global game state
BOARD=()
SIM_BOARD=()
VALID_MAP=()
FLIPS=()
HIST_SNAP=()
HIST_TURN=()
HIST_LAST=()

CURSOR_R=2
CURSOR_C=3
TURN=$BLACK
LAST_MOVE=-1
SHOW_GUIDE=1
MESSAGE=""
ORIG_STTY=""
KEY=""

init_terminal() {
    if [ -t 0 ]; then
        ORIG_STTY=$(stty -g 2>/dev/null || true)
        stty -echo -icanon 2>/dev/null || true
    fi
    # Switch to alternate screen buffer & hide cursor
    printf '%s' "${ESC}[?1049h${ESC}[?25l"
}

restore_terminal() {
    # Show cursor & leave alternate screen buffer
    printf '%s' "${RESET}${ESC}[?25h${ESC}[?1049l"
    if [ -n "$ORIG_STTY" ] && [ -t 0 ]; then
        stty "$ORIG_STTY" 2>/dev/null || true
    fi
}

cleanup() {
    restore_terminal
    exit 0
}

trap cleanup EXIT INT TERM HUP

flush_input() {
    if [ "${BASH_VERSINFO[0]:-3}" -ge 4 ]; then
        local discard=""
        while IFS= read -rsn1 -t 0.01 discard; do :; done
    fi
}

read_key() {
    KEY=""
    local c1="" c2="" c3=""
    IFS= read -rsn1 c1 || exit 0

    if [ "$c1" = "$ESC" ]; then
        if [ "${BASH_VERSINFO[0]:-3}" -ge 4 ]; then
            IFS= read -rsn1 -t 0.05 c2 || true
            if [ "$c2" = "[" ] || [ "$c2" = "O" ]; then
                IFS= read -rsn1 -t 0.05 c3 || true
            fi
        else
            # Bash 3.2 (macOS default /bin/bash) compatibility
            IFS= read -rsn1 -t 1 c2 || true
            if [ "$c2" = "[" ] || [ "$c2" = "O" ]; then
                IFS= read -rsn1 -t 1 c3 || true
            fi
        fi

        if [ "$c2" = "[" ] || [ "$c2" = "O" ]; then
            case "$c3" in
                A) KEY="UP"; return ;;
                B) KEY="DOWN"; return ;;
                C) KEY="RIGHT"; return ;;
                D) KEY="LEFT"; return ;;
            esac
        fi
        KEY="ESC"
        return
    fi

    if [ -z "$c1" ] || [ "$c1" = $'\r' ] || [ "$c1" = $'\n' ]; then
        KEY="ENTER"
        return
    fi

    if [ "$c1" = " " ]; then
        KEY="SPACE"
        return
    fi

    KEY="$c1"
}

init_board() {
    local i
    BOARD=()
    for (( i = 0; i < 64; i++ )); do
        BOARD[i]=$EMPTY
    done
    BOARD[27]=$WHITE
    BOARD[28]=$BLACK
    BOARD[35]=$BLACK
    BOARD[36]=$WHITE
}

# Sets FLIPS=() for placing $3 (player) at ($1, $2) on BOARD
compute_flips() {
    local r=$1 c=$2 player=$3
    local opp=$(( 3 - player ))
    local idx=$(( r * 8 + c ))
    FLIPS=()

    if (( BOARD[idx] != EMPTY )); then
        return
    fi

    local d dr dc nr nc nidx
    local temp=()
    for (( d = 0; d < 8; d++ )); do
        dr=${DR[d]}
        dc=${DC[d]}
        nr=$(( r + dr ))
        nc=$(( c + dc ))
        temp=()
        while (( nr >= 0 && nr < 8 && nc >= 0 && nc < 8 )); do
            nidx=$(( nr * 8 + nc ))
            if (( BOARD[nidx] == opp )); then
                temp[${#temp[@]}]=$nidx
                nr=$(( nr + dr ))
                nc=$(( nc + dc ))
            else
                break
            fi
        done
        if (( ${#temp[@]} > 0 && nr >= 0 && nr < 8 && nc >= 0 && nc < 8 )); then
            nidx=$(( nr * 8 + nc ))
            if (( BOARD[nidx] == player )); then
                FLIPS+=("${temp[@]}")
            fi
        fi
    done
}

# Updates VALID_MAP[0..63] and sets VALID_COUNT for $1 (player)
update_valid_moves() {
    local player=$1
    local r c idx
    VALID_COUNT=0
    for (( r = 0; r < 8; r++ )); do
        for (( c = 0; c < 8; c++ )); do
            idx=$(( r * 8 + c ))
            compute_flips "$r" "$c" "$player"
            if (( ${#FLIPS[@]} > 0 )); then
                VALID_MAP[idx]=1
                (( VALID_COUNT++ ))
            else
                VALID_MAP[idx]=0
            fi
        done
    done
}

# Checks if $1 (player) has at least one valid move on BOARD (sets HAS_MOVE=1 or 0)
check_has_valid_move() {
    local player=$1
    local opp=$(( 3 - player ))
    local r c idx d dr dc nr nc nidx count
    HAS_MOVE=0
    for (( r = 0; r < 8; r++ )); do
        for (( c = 0; c < 8; c++ )); do
            idx=$(( r * 8 + c ))
            (( BOARD[idx] != EMPTY )) && continue
            for (( d = 0; d < 8; d++ )); do
                dr=${DR[d]}
                dc=${DC[d]}
                nr=$(( r + dr ))
                nc=$(( c + dc ))
                count=0
                while (( nr >= 0 && nr < 8 && nc >= 0 && nc < 8 )); do
                    nidx=$(( nr * 8 + nc ))
                    if (( BOARD[nidx] == opp )); then
                        (( count++ ))
                        nr=$(( nr + dr ))
                        nc=$(( nc + dc ))
                    else
                        break
                    fi
                done
                if (( count > 0 && nr >= 0 && nr < 8 && nc >= 0 && nc < 8 )); then
                    nidx=$(( nr * 8 + nc ))
                    if (( BOARD[nidx] == player )); then
                        HAS_MOVE=1
                        return
                    fi
                fi
            done
        done
    done
}

apply_move_on_board() {
    local idx=$1 player=$2
    compute_flips $(( idx / 8 )) $(( idx % 8 )) "$player"
    BOARD[idx]=$player
    local f
    for f in "${FLIPS[@]}"; do
        BOARD[f]=$player
    done
}

# Counts valid moves for $1 (player) on SIM_BOARD (sets SIM_MOBILITY)
count_sim_mobility() {
    local player=$1
    local opp=$(( 3 - player ))
    local r c idx d dr dc nr nc nidx count
    SIM_MOBILITY=0
    for (( r = 0; r < 8; r++ )); do
        for (( c = 0; c < 8; c++ )); do
            idx=$(( r * 8 + c ))
            (( SIM_BOARD[idx] != EMPTY )) && continue
            for (( d = 0; d < 8; d++ )); do
                dr=${DR[d]}
                dc=${DC[d]}
                nr=$(( r + dr ))
                nc=$(( c + dc ))
                count=0
                while (( nr >= 0 && nr < 8 && nc >= 0 && nc < 8 )); do
                    nidx=$(( nr * 8 + nc ))
                    if (( SIM_BOARD[nidx] == opp )); then
                        (( count++ ))
                        nr=$(( nr + dr ))
                        nc=$(( nc + dc ))
                    else
                        break
                    fi
                done
                if (( count > 0 && nr >= 0 && nr < 8 && nc >= 0 && nc < 8 )); then
                    nidx=$(( nr * 8 + nc ))
                    if (( SIM_BOARD[nidx] == player )); then
                        (( SIM_MOBILITY++ ))
                        break
                    fi
                fi
            done
        done
    done
}

# Chooses CPU move for $1 (player); sets CPU_CHOICE_IDX
choose_cpu_move() {
    local player=$1
    local opp=$(( 3 - player ))
    local empty_cnt=0 i r c idx f score pos_score my_stones opp_stones
    local best_score=-999999
    local best_moves=()

    for (( i = 0; i < 64; i++ )); do
        (( BOARD[i] == EMPTY )) && (( empty_cnt++ ))
    done

    for (( r = 0; r < 8; r++ )); do
        for (( c = 0; c < 8; c++ )); do
            idx=$(( r * 8 + c ))
            (( VALID_MAP[idx] == 0 )) && continue

            compute_flips "$r" "$c" "$player"
            SIM_BOARD=("${BOARD[@]}")
            SIM_BOARD[idx]=$player
            for f in "${FLIPS[@]}"; do
                SIM_BOARD[f]=$player
            done

            if (( empty_cnt <= 10 )); then
                my_stones=0
                opp_stones=0
                for (( i = 0; i < 64; i++ )); do
                    if (( SIM_BOARD[i] == player )); then
                        (( my_stones++ ))
                    elif (( SIM_BOARD[i] == opp )); then
                        (( opp_stones++ ))
                    fi
                done
                score=$(( (my_stones - opp_stones) * 10 + WEIGHTS[idx] ))
            else
                pos_score=0
                for (( i = 0; i < 64; i++ )); do
                    if (( SIM_BOARD[i] == player )); then
                        pos_score=$(( pos_score + WEIGHTS[i] ))
                    elif (( SIM_BOARD[i] == opp )); then
                        pos_score=$(( pos_score - WEIGHTS[i] ))
                    fi
                done
                count_sim_mobility "$opp"
                score=$(( pos_score - SIM_MOBILITY * 8 ))
            fi

            if (( score > best_score )); then
                best_score=$score
                best_moves=("$idx")
            elif (( score == best_score )); then
                best_moves[${#best_moves[@]}]=$idx
            fi
        done
    done

    local pick=$(( RANDOM % ${#best_moves[@]} ))
    CPU_CHOICE_IDX=${best_moves[pick]}
}

save_history() {
    local snap="" i
    for (( i = 0; i < 64; i++ )); do
        snap+="${BOARD[i]}"
    done
    local hlen=${#HIST_SNAP[@]}
    HIST_SNAP[hlen]="$snap"
    HIST_TURN[hlen]="$TURN"
    HIST_LAST[hlen]="$LAST_MOVE"
}

pop_history() {
    local hlen=${#HIST_SNAP[@]}
    if (( hlen == 0 )); then
        return 1
    fi
    local top=$(( hlen - 1 ))
    local snap="${HIST_SNAP[top]}"
    TURN=${HIST_TURN[top]}
    LAST_MOVE=${HIST_LAST[top]}

    unset 'HIST_SNAP[top]'
    unset 'HIST_TURN[top]'
    unset 'HIST_LAST[top]'
    if (( top == 0 )); then
        HIST_SNAP=()
        HIST_TURN=()
        HIST_LAST=()
    else
        HIST_SNAP=("${HIST_SNAP[@]}")
        HIST_TURN=("${HIST_TURN[@]}")
        HIST_LAST=("${HIST_LAST[@]}")
    fi

    local i
    for (( i = 0; i < 64; i++ )); do
        BOARD[i]=${snap:i:1}
    done
    return 0
}

format_coord() {
    local idx=$1
    if (( idx < 0 )); then
        COORD_STR="-"
    else
        local r=$(( idx / 8 ))
        local c=$(( idx % 8 ))
        COORD_STR="${COL_LABELS[c]}$(( r + 1 ))"
    fi
}

draw_game() {
    local mode_label=$1
    local black_cnt=0 white_cnt=0 i r c idx stone is_cursor is_valid is_last
    for (( i = 0; i < 64; i++ )); do
        if (( BOARD[i] == BLACK )); then
            (( black_cnt++ ))
        elif (( BOARD[i] == WHITE )); then
            (( white_cnt++ ))
        fi
    done

    local b_badge="${BG_BLACK}  ${RESET}"
    local w_badge="${BG_WHITE}  ${RESET}"
    local turn_str
    if (( TURN == BLACK )); then
        turn_str="${b_badge} 黒 (先手)"
    else
        turn_str="${w_badge} 白 (後手)"
    fi

    format_coord "$LAST_MOVE"
    local b_num="$black_cnt" w_num="$white_cnt"
    (( black_cnt < 10 )) && b_num=" ${black_cnt}"
    (( white_cnt < 10 )) && w_num=" ${white_cnt}"

    local nl="${ESC}[K"$'\n'
    local frame="${ESC}[H"
    frame+="${BOLD}=== CLI OTHELLO (.sh) ===${RESET}  [${mode_label}]${nl}"
    frame+="${nl}"
    frame+="  スコア: ${b_badge} 黒 ${BOLD}${b_num}${RESET}  -  ${w_badge} 白 ${BOLD}${w_num}${RESET}${nl}"
    frame+="  手番  : ${turn_str}    直前の手: ${FG_CYAN}${COORD_STR}${RESET}${nl}"
    frame+="${nl}"
    frame+="     A    B    C    D    E    F    G    H  ${nl}"

    local border="   ${BG_GREEN}${FG_BLACK}+----+----+----+----+----+----+----+----+${RESET}"
    local sep="${BG_GREEN}${FG_BLACK}|${RESET}"
    frame+="${border}${nl}"

    local row_line cell l_pad r_pad mid
    for (( r = 0; r < 8; r++ )); do
        row_line=" $(( r + 1 )) ${sep}"
        for (( c = 0; c < 8; c++ )); do
            idx=$(( r * 8 + c ))
            stone=${BOARD[idx]}
            is_cursor=0
            (( r == CURSOR_R && c == CURSOR_C )) && is_cursor=1
            is_valid=${VALID_MAP[idx]:-0}
            is_last=0
            (( idx == LAST_MOVE )) && is_last=1

            if (( is_cursor )); then
                if (( stone == BLACK )); then
                    mid="${BG_BLACK}  "
                elif (( stone == WHITE )); then
                    mid="${BG_WHITE}  "
                elif (( is_valid && SHOW_GUIDE )); then
                    mid="${BG_YELLOW}${FG_BLACK}${BOLD}.."
                else
                    mid="${BG_YELLOW}  "
                fi
                cell="${BG_YELLOW}${FG_BLACK}${BOLD}[${mid}${BG_YELLOW}${FG_BLACK}${BOLD}]${RESET}"
            else
                if (( is_last )); then
                    l_pad="${BG_GREEN}${FG_RED}${BOLD}>"
                    r_pad="${BG_GREEN}${FG_RED}${BOLD}<${RESET}"
                else
                    l_pad="${BG_GREEN} "
                    r_pad="${BG_GREEN} ${RESET}"
                fi

                if (( stone == BLACK )); then
                    cell="${l_pad}${BG_BLACK}  ${r_pad}"
                elif (( stone == WHITE )); then
                    cell="${l_pad}${BG_WHITE}  ${r_pad}"
                elif (( is_valid && SHOW_GUIDE )); then
                    cell="${BG_GREEN}${FG_YELLOW}${BOLD} .. ${RESET}"
                else
                    cell="${BG_GREEN}    ${RESET}"
                fi
            fi
            row_line+="${cell}${sep}"
        done
        frame+="${row_line}${nl}"
        frame+="${border}${nl}"
    done

    frame+="${nl}"
    if [ -n "$MESSAGE" ]; then
        frame+="  ${FG_YELLOW}${BOLD}${MESSAGE}${RESET}${nl}"
    else
        frame+="${nl}"
    fi
    frame+="${nl}"

    local guide_state="OFF"
    (( SHOW_GUIDE )) && guide_state="ON"
    frame+="  ${FG_GRAY}[↑↓←→] 移動  [Enter] 決定  [U] 待った  [G] ガイド(${guide_state})  [M] メニュー  [Q] 終了${RESET}${nl}"
    frame+="${ESC}[J"

    printf '%s' "$frame"
}

select_menu() {
    local labels=(
        "1人プレイ（あなたが 黒・先手 vs CPU）"
        "1人プレイ（あなたが 白・後手 vs CPU）"
        "2人プレイ（ローカル対人戦）"
        "終了"
    )
    local codes=("cpu_black" "cpu_white" "pvp" "quit")
    local idx=0 i
    local nl="${ESC}[K"$'\n'

    while true; do
        local frame="${ESC}[H"
        frame+="${LOGO_BANNER}"
        frame+="${nl}"
        frame+="  モードを選択してください（↑↓で選択 / Enterで決定）:${nl}"
        frame+="${nl}"

        for (( i = 0; i < 4; i++ )); do
            if (( i == idx )); then
                frame+="  ${FG_YELLOW}${BOLD}> ${labels[i]}${RESET}${nl}"
            else
                frame+="    ${labels[i]}${nl}"
            fi
        done

        frame+="${nl}"
        frame+="  ${FG_GRAY}[Q] 終了${RESET}${nl}"
        frame+="${ESC}[J"
        printf '%s' "$frame"

        read_key
        case "$KEY" in
            UP|w|W|k|K)
                idx=$(( (idx + 3) % 4 ))
                ;;
            DOWN|s|S|j|J)
                idx=$(( (idx + 1) % 4 ))
                ;;
            ENTER|SPACE)
                MENU_CHOICE="${codes[idx]}"
                return
                ;;
            q|Q)
                MENU_CHOICE="quit"
                return
                ;;
        esac
    done
}

play_game() {
    local mode=$1
    local mode_label=""
    local cpu_player=0

    case "$mode" in
        cpu_black)
            mode_label="vs CPU (あなた: 黒)"
            cpu_player=$WHITE
            ;;
        cpu_white)
            mode_label="vs CPU (あなた: 白)"
            cpu_player=$BLACK
            ;;
        pvp)
            mode_label="2人対戦"
            cpu_player=0
            ;;
    esac

    init_board
    TURN=$BLACK
    CURSOR_R=2
    CURSOR_C=3
    LAST_MOVE=-1
    SHOW_GUIDE=1
    MESSAGE=""
    HIST_SNAP=()
    HIST_TURN=()
    HIST_LAST=()

    while true; do
        update_valid_moves "$TURN"
        local opp=$(( 3 - TURN ))

        if (( VALID_COUNT == 0 )); then
            check_has_valid_move "$opp"
            if (( HAS_MOVE == 0 )); then
                # Game over
                local black_cnt=0 white_cnt=0 i result
                for (( i = 0; i < 64; i++ )); do
                    (( BOARD[i] == BLACK )) && (( black_cnt++ ))
                    (( BOARD[i] == WHITE )) && (( white_cnt++ ))
                done
                if (( black_cnt > white_cnt )); then
                    result="試合終了！ ${black_cnt} 対 ${white_cnt} で【黒】の勝ちです！"
                elif (( white_cnt > black_cnt )); then
                    result="試合終了！ ${black_cnt} 対 ${white_cnt} で【白】の勝ちです！"
                else
                    result="試合終了！ ${black_cnt} 対 ${white_cnt} で引き分けです！"
                fi
                MESSAGE="${result}  ([Enter/M] メニューへ  [U] 待った  [Q] 終了)"
                draw_game "$mode_label"

                while true; do
                    read_key
                    case "$KEY" in
                        ENTER|SPACE|m|M|ESC)
                            GAME_ACTION="menu"
                            return
                            ;;
                        u|U)
                            if pop_history; then
                                MESSAGE="1手戻しました。"
                                break
                            fi
                            ;;
                        q|Q)
                            GAME_ACTION="quit"
                            return
                            ;;
                    esac
                done
                continue
            fi

            # Pass turn
            local who="白"
            (( TURN == BLACK )) && who="黒"
            MESSAGE="${who}は置ける場所がないためパスします（[Enter]で続行）"
            draw_game "$mode_label"
            while true; do
                read_key
                case "$KEY" in
                    ENTER|SPACE)
                        break
                        ;;
                    m|M|ESC)
                        GAME_ACTION="menu"
                        return
                        ;;
                    q|Q)
                        GAME_ACTION="quit"
                        return
                        ;;
                esac
            done
            TURN=$opp
            MESSAGE=""
            continue
        fi

        # CPU Turn
        if (( TURN == cpu_player )); then
            local saved_valid=("${VALID_MAP[@]}")
            VALID_MAP=()
            MESSAGE="CPUが思考中..."
            draw_game "$mode_label"
            VALID_MAP=("${saved_valid[@]}")

            sleep 0.4 2>/dev/null || sleep 1
            flush_input
            choose_cpu_move "$TURN"
            apply_move_on_board "$CPU_CHOICE_IDX" "$TURN"
            LAST_MOVE=$CPU_CHOICE_IDX
            TURN=$opp
            format_coord "$LAST_MOVE"
            MESSAGE="CPUが ${COORD_STR} に置きました。"
            continue
        fi

        # Human Turn
        draw_game "$mode_label"
        read_key
        case "$KEY" in
            UP|w|W|k|K)
                CURSOR_R=$(( (CURSOR_R + 7) % 8 ))
                MESSAGE=""
                ;;
            DOWN|s|S|j|J)
                CURSOR_R=$(( (CURSOR_R + 1) % 8 ))
                MESSAGE=""
                ;;
            LEFT|a|A|h|H)
                CURSOR_C=$(( (CURSOR_C + 7) % 8 ))
                MESSAGE=""
                ;;
            RIGHT|d|D|l|L)
                CURSOR_C=$(( (CURSOR_C + 1) % 8 ))
                MESSAGE=""
                ;;
            ENTER|SPACE)
                local pos=$(( CURSOR_R * 8 + CURSOR_C ))
                if (( VALID_MAP[pos] == 1 )); then
                    save_history
                    apply_move_on_board "$pos" "$TURN"
                    LAST_MOVE=$pos
                    TURN=$opp
                    MESSAGE=""
                else
                    MESSAGE="そのマスには置けません！"
                fi
                ;;
            u|U)
                if pop_history; then
                    MESSAGE="1手戻しました。"
                else
                    MESSAGE="これ以上戻せません。"
                fi
                ;;
            g|G)
                SHOW_GUIDE=$(( 1 - SHOW_GUIDE ))
                MESSAGE=""
                ;;
            m|M|ESC)
                GAME_ACTION="menu"
                return
                ;;
            q|Q)
                GAME_ACTION="quit"
                return
                ;;
        esac
    done
}

main() {
    init_terminal
    init_logo
    while true; do
        select_menu
        if [ "$MENU_CHOICE" = "quit" ]; then
            break
        fi
        play_game "$MENU_CHOICE"
        if [ "$GAME_ACTION" = "quit" ]; then
            break
        fi
    done
}

main "$@"

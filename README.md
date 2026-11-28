<p align="center">
  <img src="assets/logo.png" alt="Terminersi" width="720">
</p>

# Terminersi

ターミナル（CLI）上で矢印キー操作と `Enter` キーで遊べる、純粋な Bash 製オセロ（リバーシ）ツールです。外部の実行環境や追加パッケージなしで動作します。

## 主な機能

* **直感的なキー操作**: 矢印キー（`↑` `↓` `←` `→`）でカーソルを動かし、`Enter`（または `Space`）で石を配置できます（`WASD` や `HJKL` での移動にも対応）。

* **3つの対戦モード**:

  * 1人プレイ（黒・先手 vs CPU）

  * 1人プレイ（白・後手 vs CPU）

  * 2人プレイ（ローカル対人戦）

* **思考ルーチン搭載の CPU**: 序盤〜中盤は盤面評価と相手の着手可能数（モビリティ）を考慮し、終盤は石数を重視して手を選択します。

* **便利なアシスト機能**:

  * 置ける場所（合法手）のハイライト表示（`G` キーで ON / OFF 切替）

  * 直前に置かれた石の強調表示

  * 1手戻す「待った」機能（`U` キー）

## 必要要件

* **Bash**（macOS 標準の Bash 3.2、Linux、WSL、Git Bash など）

## インストールと起動方法

### ワンライナー

macOS と Linux では、次のコマンドで `~/.local/bin/terminersi` に入ります。

```bash
curl -fsSL https://raw.githubusercontent.com/econanringo/Terminersi/main/install.sh | bash
```

`~/.local/bin` が `PATH` に無いときは、インストーラーが表示する1行をシェルの設定に追加してください。起動は `terminersi` です。

### Homebrew

```bash
brew tap econanringo/tap https://github.com/econanringo/Terminersi
brew trust econanringo/tap
brew install terminersi
```

### リポジトリから直接

```bash
chmod +x main.sh
./main.sh
```

実行権限を付けずに `bash main.sh` で起動することもできます。

## 操作方法

### メニュー画面

| キー | 動作 | 
| ----- | ----- | 
| `↑` / `↓`（または `W` / `S`、`K` / `J`） | モードの選択 | 
| `Enter` / `Space` | 選択したモードで開始 | 
| `Q` | 終了 | 

### 対局画面

| キー | 動作 | 
| ----- | ----- | 
| `↑` / `↓` / `←` / `→`（または `WASD` / `HJKL`） | カーソル移動（端まで行くと反対側へループ） | 
| `Enter` / `Space` | カーソル位置に石を置く | 
| `U` | 1手戻す（待った） | 
| `G` | 置ける場所のガイド（`..`）表示の ON / OFF 切り替え | 
| `M` / `Esc` | メニュー画面へ戻る | 
| `Q` / `Ctrl+C` | ゲームを終了して元のターミナル画面に復帰 | 


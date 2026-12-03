# ruff

## ruff とは
Python の **Lint（問題のある書き方の検出）とフォーマッタ（コード整形）** を 1 つにまとめたツール。Rust 製で非常に速い。

| ruff | Spring（Java）で言うと |
|---|---|
| `ruff check` | Checkstyle / SpotBugs / SonarLint |
| `ruff format` | Spotless / google-java-format |

## このプロジェクトでやったこと
```bash
cd backend
uv add --dev ruff        # 開発時だけ使うライブラリとして追加（本番には入らない）
```
`backend/pyproject.toml` に設定を書いた:
```toml
[tool.ruff]
target-version = "py313"

[tool.ruff.lint]
select = ["E", "F", "W", "I", "UP", "B", "SIM"]
```

| ルール | 内容 | 例 |
|---|---|---|
| E / W | pycodestyle（PEP 8 のスタイル） | 1 行が長すぎる、空白の位置 |
| F | pyflakes（バグの元） | 未使用の import、未定義の変数 |
| I | isort（import の並び順） | 標準ライブラリ → 外部 → 自作 の順 |
| UP | pyupgrade（古い書き方） | `List[int]` → `list[int]` |
| B | bugbear（ハマりやすい書き方） | 引数のデフォルト値に `[]` を使う |
| SIM | simplify（もっと簡単に書ける） | 不要な `if ...: return True else: return False` |

- `target-version` は「この Python のバージョンで使える書き方を前提にする」という意味（UP ルールが新しい書き方を提案する基準になる）
- ルールの一覧: https://docs.astral.sh/ruff/rules/

## よく使うコマンド
| コマンド | 意味 |
|---|---|
| `uv run ruff check` | 問題を検出する |
| `uv run ruff check --fix` | 自動で直せるもの（`[*]` 付き）を直す |
| `uv run ruff format` | コードを整形する |
| `uv run ruff format --check` | 整形が必要か確認だけする（CI 用、ファイルは変えない） |

例: 未使用の import を入れると
```
F401 [*] `os` imported but unused
```
`[*]` は `--fix` で自動修正できる印。

## CI での使い方
`.github/workflows/backend-ci.yml` で PR ごとに実行（[GitHub Actions](github-actions.md) 参照）。
- `ruff check --output-format=github` にすると、違反が PR の差分画面に注釈で表示される
- `ruff format --check` は整形が揃っていなければ失敗する。直すのはローカルで `uv run ruff format`

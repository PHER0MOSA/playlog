# mypy

## mypy とは
Python の **型チェッカー**。Python は実行時まで型を確認しないが、型ヒント（`-> None`、`x: int` など）を書いておくと、mypy が実行前に矛盾を見つける。

- Spring（Java）で言うと、javac がコンパイル時に型の不一致をエラーにするのと同じ役割
- 型ヒントは実行には影響しない（書き間違えても Python はそのまま動く）。チェックするのは mypy

```python
def main() -> None:       # 戻り値なし（Java の void）
    print("Hello")

count: int = "1"          # mypy がエラーにする（Java の int count = "1"; と同じ）
```

## このプロジェクトでやったこと
```bash
cd backend
uv add --dev mypy
```
`backend/pyproject.toml`:
```toml
[tool.mypy]
strict = true
```

### strict とは
すべての関数に型ヒントを書くことを必須にするなど、厳しいチェックをまとめて有効にする設定。
- 最初から strict にしておくと、後から型ヒントを足して回る手間がない
- FastAPI / pydantic / SQLAlchemy は型ヒント前提のライブラリなので相性が良い

## よくあるエラー
| エラー | 意味 | 直し方 |
|---|---|---|
| `Function is missing a return type annotation [no-untyped-def]` | 関数に戻り値の型がない | `-> None` などを書く |
| `Call to untyped function "main" in typed context [no-untyped-call]` | 型ヒントのない関数を呼んでいる | 呼ばれる側に型ヒントを書く |
| `Incompatible types in assignment [assignment]` | 宣言した型と違う値を代入 | 値か型を直す |

最初に `uv init` が作った `main.py` は `def main():` だったので、上の 2 つ（`no-untyped-def`、`no-untyped-call`）が出た。`def main() -> None:` にして解消。

## よく使うコマンド
| コマンド | 意味 |
|---|---|
| `uv run mypy .` | カレントフォルダ以下をチェック |
| `uv run mypy main.py` | ファイルを指定してチェック |

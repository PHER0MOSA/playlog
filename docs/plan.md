# playlog 開発計画

## Context
X にゲームの投稿（コメント・画像・動画）をしているが、後から見返しにくい。
**ゲームごとにまとまった形で思い出を振り返れるサイト**を作る。
同時に Claude / AWS（EC2・S3・CloudFront）/ Docker / React / Python / Webアプリ開発の学習を目的とする。

決定事項:
- 投稿はサイトに手動で行う（X からの取り込みはしない）
- **編集（投稿・変更・削除）は自分だけ**（管理者 1 人、ユーザー登録機能なし）
- **閲覧は投稿ごとに公開／非公開を選ぶ。初期値は非公開**。公開投稿は誰でも見られ、非公開投稿は自分だけが見られる（著作権への配慮。詳細は「著作権への配慮」）
- 投稿時にゲームを選択（または新規作成）して紐付ける
- **EC2（Linux サーバー 1 台）上で、Docker Compose により Nginx・FastAPI・PostgreSQL を動かす**
- **画像・動画は開発段階から本物の S3 を使い、S3 を重点的に学ぶ**（非公開バケット + CloudFront 配信）
- まずローカル（WSL Ubuntu）で完成させ、その後 EC2 に載せる

## 技術構成
```
ブラウザ（React：画面を組み立てる）
   ├─ HTTPS ─→ EC2（1台、Docker Compose）
   │             ├ nginx コンテナ : React のビルド済みファイル配信 + /api を api へ中継 + HTTPS
   │             ├ api コンテナ   : FastAPI（Uvicorn）
   │             └ db コンテナ    : PostgreSQL（ボリュームに保存、5432 は外部非公開）
   │
   ├─ 公開メディアの閲覧 ──→ CloudFront ──(OAC, public/* のみ)──→ S3（非公開バケット）
   ├─ 非公開メディアの閲覧 ─→ S3 署名付き GET URL（ログイン中の自分にだけ API が発行）
   └─ 投稿 ────────────────→ S3 へ直接アップロード（API が発行した署名付き PUT URL を使用）
```
| 役割 | ローカル段階 | EC2 段階 |
|---|---|---|
| 画面 | Vite 開発サーバー（Node.js） | ビルド済みファイルを nginx コンテナで配信（本番に Node.js は不要） |
| API | uvicorn を直接起動 | api コンテナ |
| DB | PostgreSQL コンテナ（docker compose） | 同じく PostgreSQL コンテナ |
| 画像・動画 | 開発用 S3 バケット（`playlog-dev-media`） | 本番用 S3 バケット + CloudFront |
| AWS の認証情報 | IAM ユーザーのアクセスキー（開発用バケットのみ許可） | EC2 の IAM ロール（アクセスキーを置かない） |
| ログイン | Step 5 で追加 | 同じ仕組み + HTTPS 必須 |

- Node.js は開発・ビルド用（React のコードをブラウザが読める JavaScript に変換する）
- S3 操作は `storage.py` にまとめる（署名付き URL 発行・移動・削除・配信 URL 生成・キャッシュ削除）。テストでは差し替え可能にする
- 費用の目安: EC2 t4g.small で月 2,500 円前後。S3 は 1GB あたり月 4 円程度、CloudFront は個人規模なら無料枠内

## 公開／非公開の仕組み
- **Post に `is_public`（初期値 false）** を持たせる
- **S3 のキーを公開状態で分ける**: 公開投稿のメディアは `public/`、非公開は `private/` に置く
  - CloudFront は `public/*` だけを配信する。`private/` は CloudFront からも見えない
  - 非公開メディアは、ログイン中の自分にだけ API が短時間有効な署名付き GET URL を発行して表示する
- **公開状態の切り替え**: API がメディアを `public/` ↔ `private/` へ移動（S3 の CopyObject + DeleteObject）
  - 非公開にしたときは、CloudFront のキャッシュも削除（Invalidation）して古いコピーを消す
  - ※ 一度公開したものを他人が保存していた場合までは取り消せない。公開前に確認する運用にする
- **API の返す内容**: 未ログインでは公開投稿だけを返す。ログイン中は全投稿を返す
  - ゲーム一覧には、未ログインでは公開投稿が 1 件以上あるゲームだけを、公開投稿の件数とともに表示する
  - 非公開投稿の ID を直接指定されても、未ログインなら 404 を返す（存在自体を見せない）

## 著作権への配慮
※ 法的助言ではなく一般的な考え方。判断に迷う場合は専門家に確認する
- ゲームの画像・動画・BGM の著作権はゲーム会社にある。自分だけで見るなら私的使用の範囲だが、公開するにはゲーム会社の許可（ガイドライン）が前提
- **Game に `guideline_url`（ゲーム会社の投稿ガイドライン）と `copyright_notice`（例: © ○○○）を持たせる**
  - 公開ページでは、ゲームごとに著作権表示を出す
  - `guideline_url` が未登録のゲームの投稿を公開しようとしたら、確認ダイアログを出す
- 運用ルール（公開前に確認すること）
  - そのゲームのガイドラインで、個人の非営利サイトへの投稿が認められているか
  - ネタバレ禁止の範囲、BGM・特定シーンの除外がないか
  - 他プレイヤーの名前などが映り込んでいないか
- カバー画像は公式画像を使わず、自分の投稿のスクショから選ぶ（その投稿が非公開なら、未ログイン時は仮の画像を表示）
- 広告などの収益化はしない

## S3 で学ぶこと
| テーマ | 内容 | Step |
|---|---|---|
| バケットと IAM | 開発用バケット作成、そのバケットだけ読み書きできる最小権限ポリシー | 2 |
| 署名付き URL（PUT） | API が期限付きのアップロード URL を発行 → ブラウザから S3 へ直接 PUT | 4 |
| CORS | ブラウザ（localhost / 本番ドメイン）から S3 への PUT を許可する設定 | 4 |
| ブロックパブリックアクセス + CloudFront（OAC） | バケットは非公開のまま、`public/*` だけを CloudFront 経由で公開 | 4（開発用）/ 8（本番） |
| 署名付き URL（GET） | 非公開メディアを、ログイン中の自分にだけ期限付きで見せる | 5 |
| オブジェクトの移動・キャッシュ削除 | 公開状態の切り替えで `public/` ↔ `private/` を移動、CloudFront Invalidation | 5 |
| IAM ロール | EC2 にロールを付け、アクセスキーなしで S3 を操作 | 8 |
| バージョニング・ライフサイクル | DB バックアップを S3 へ。30 日で自動削除 / 安い保存クラスへ移動、誤削除からの復元 | 8 |
| 静的サイトホスティング | React を S3 + CloudFront から配信（nginx 配信と比較） | 9（発展） |

## 認証（編集は自分だけ）
- 管理者は 1 人。ユーザー表・登録 API は作らない
- 管理者パスワードは argon2 でハッシュ化した値だけを環境変数 `ADMIN_PASSWORD_HASH` に置く（生成用スクリプト `backend/scripts/hash_password.py`）
- ログイン: `POST /api/auth/login` でハッシュと照合 → 推測不能なセッション ID（`secrets.token_urlsafe`）を発行
  - DB の `sessions` テーブルに有効期限（7 日）付きで保存（ID はハッシュ化して保存）
  - Cookie 属性: HttpOnly / Secure（本番）/ SameSite=Lax / Path=/
- ログアウト: `POST /api/auth/logout` で DB のセッションを削除し Cookie を消す（即時無効）
- ログイン状態の確認: `GET /api/auth/me` → React が編集ボタン表示の切り替えに使う
- API の保護: FastAPI の `Depends` で 2 種類のチェックを用意（`auth.py`）
  - `require_admin`: 未ログインなら 401。投稿・変更・削除・公開状態の切り替え・署名付き URL 発行のすべてに付ける
  - `optional_admin`: ログイン中かどうかだけを判定。閲覧系 API で非公開投稿を返すかの切り替えに使う（「公開／非公開の仕組み」参照）
- CSRF 対策: SameSite=Lax に加え、編集系リクエストは `Origin` ヘッダーが自サイトであることを確認
  - 画面と API は同一オリジン（本番は nginx、開発は Vite の proxy で `/api` を FastAPI へ中継）にして CORS 設定を不要にする
- 総当たり対策: ログイン失敗を `login_attempts` テーブルに記録し、15 分間に 5 回失敗で一時ロック。本番は nginx の `limit_req` でも制限
- React 側の表示制御（編集ボタン・非公開投稿）は見た目だけ。実際の保護は必ずサーバー側で行う

## データモデル
- **Game**: id, title, platform（任意）, guideline_url（任意）, copyright_notice（任意）, cover_media_id（任意）, created_at
- **Post**: id, game_id, body（コメント）, played_at（遊んだ日）, **is_public（初期値 false）**, created_at
- **Media**: id, post_id, kind（image / video）, s3_key（`public/…` または `private/…`）, content_type, size
- **Session**: id_hash, created_at, expires_at
- **LoginAttempt**: id, ip, succeeded, created_at

## 画面
1. ゲーム一覧 … カバー画像と投稿数をカードで表示（未ログインでは公開投稿があるゲームのみ）
2. ゲーム詳細 … そのゲームの投稿を時系列で表示、著作権表示（未ログインでは公開投稿のみ）
3. 投稿作成・編集 … ゲーム選択（その場で新規作成も可）、コメント、画像/動画添付、**公開／非公開の切り替え**（ログイン時のみ）
4. ゲーム作成・編集 … タイトル、機種、ガイドライン URL、著作権表示、カバー画像（ログイン時のみ）
5. ログイン画面
- ログイン中は、非公開投稿に「非公開」バッジを表示する

## ディレクトリ構成
```
playlog/
  compose.yaml        # ローカル用（Step 0 は db のみ、Step 6 で全体）
  frontend/           # React (Vite)
  backend/            # FastAPI
    app/ main.py, models.py, schemas.py, storage.py, auth.py, routers/
    migrations/       # Alembic
    scripts/          # 管理者パスワードのハッシュ生成など
    tests/
    Dockerfile        # Step 6 で追加
  deploy/             # nginx 設定（+ React ビルド用 Dockerfile）、本番用 compose、手順メモ
```
※ アクセスキーなどの秘密情報は `.env` に置き、`.gitignore` で Git に含めない

## 進め方（マイルストーン）
各ステップが終わるたびに動作確認し、コミットする。

**Step 0: 開発環境の準備**
- Docker（導入済み）、Python 用に uv、React 用に Node.js（nvm）を導入
- `compose.yaml` で PostgreSQL コンテナを起動（コンテナ・イメージ・ボリュームの基本を学ぶ）

**Step 1: バックエンドの土台**
- FastAPI + SQLAlchemy + PostgreSQL、Alembic でテーブル作成（`is_public`、`guideline_url`、`copyright_notice` も最初から含める）
- Game / Post の CRUD API を作成、pytest でテスト

**Step 2: AWS 準備（前倒し）**
- AWS アカウント作成、ルートユーザーの MFA、請求アラート設定
- 作業用 IAM ユーザー作成、AWS CLI 導入
- 開発用 S3 バケット作成、アプリ用の最小権限 IAM ユーザー（アクセスキー）作成
- AWS CLI でファイルのアップロード・一覧・削除を試す

**Step 3: フロントエンドの土台**
- Vite + React + TypeScript をセットアップし、ゲーム一覧・詳細画面を API とつなぐ

**Step 4: 投稿機能と S3 連携**
- 投稿フォーム（ゲーム選択・新規作成）
- API に署名付き PUT URL の発行エンドポイントを追加 → ブラウザから S3 へ直接アップロード（初期値の非公開に合わせて `private/` へ）→ 完了後に Media を登録
- S3 の CORS 設定
- 開発用 CloudFront ディストリビューション（OAC、`public/*` のみ配信）を作成
- 投稿削除時に S3 のファイルも削除

**Step 5: ログイン・公開設定と仕上げ**
- 管理者ログイン（sessions テーブル、Cookie）、`require_admin` / `optional_admin`、Origin チェック、ログイン失敗ロック、`/api/auth/me` で編集ボタン表示
- 未ログイン時は公開投稿だけを返すようにする
- 非公開メディアを署名付き GET URL で表示
- 公開／非公開の切り替え（`public/` ↔ `private/` の移動、非公開化時の CloudFront Invalidation）、ガイドライン未登録時の確認ダイアログ、著作権表示
- 編集・削除、並び替え、見た目の調整 → ローカル版完成

**Step 6: 全体を Docker 化**
- backend の Dockerfile、React をビルドして nginx に入れる Dockerfile（マルチステージビルド）を作成
- compose で nginx / api / db を一括起動し、ローカルで本番と同じ構成を確認

**Step 7: EC2 に載せる**
- EC2 作成（セキュリティグループ: SSH は自分の IP のみ、HTTP/HTTPS 開放）、SSH 接続
- EC2 に Docker を導入、本番用 compose で起動（再起動時の自動起動も設定）
- ドメイン取得 + Let's Encrypt で HTTPS 化
- nginx の `limit_req` でログイン API を制限

**Step 8: 本番の S3 / CloudFront と運用**
- 本番用バケット + CloudFront（OAC、`public/*` のみ、独自ドメイン `media.〜`、ACM 証明書）
- EC2 に IAM ロールを付与し、アクセスキーなしで S3 を操作
- `pg_dump` を cron で定期実行し S3 へ。バージョニングとライフサイクルルールを設定

**Step 9（任意）: 発展**
- React を S3 + CloudFront から配信する構成に変えて nginx 配信と比較
- イメージを ECR に置き、GitHub Actions で自動ビルド・デプロイ
- ECS（Fargate）や RDS に移して、EC2 自前運用との違いを比較
- Terraform / CDK でインフラのコード化
- 二段階認証（TOTP：スマホアプリの 6 桁コード）
- Claude API で振り返りの要約を作る、などの拡張

## 動作確認
- バックエンド: `pytest`、`uvicorn` 起動後に `/docs`（Swagger UI）から API を叩く
- S3: アップロード後に AWS コンソール / CLI で開発用バケットにファイルがあること、S3 の URL を直接開くと拒否され CloudFront の URL では表示されることを確認
- フロントエンド: `npm run dev` で「ゲーム作成 → 投稿（画像・動画付き）→ ゲーム詳細に表示」を通しで確認
- 認証:
  - すべての編集系 API を未ログインで呼ぶと 401 になること（pytest で一覧を回して付け忘れを検出）
  - 誤ったパスワードで 401、5 回失敗後は正しいパスワードでもロックされること
  - ログイン後に編集でき、ログアウト後は同じ Cookie で 401 になること
  - 他オリジンの `Origin` ヘッダー付きの編集リクエストが 403 になること
- 公開／非公開:
  - 未ログインで、非公開投稿が一覧に出ず、ID 直指定でも 404 になること
  - 非公開メディアの CloudFront URL が 403 になり、ログイン中は署名付き URL で表示できること
  - 公開 → 非公開に切り替えると、ファイルが `private/` に移動し、元の CloudFront URL で見られなくなること
- Docker: `docker compose up` だけで全体が起動し、同じ流れが動くことを確認
- EC2: 公開 URL で同じ流れを確認。外部から 5432 に接続できないこと、EC2 上にアクセスキーがないことも確認

## まず着手するもの
Step 0（開発環境の準備）→ Step 1（バックエンドの土台）→ Step 2（AWS 準備）。

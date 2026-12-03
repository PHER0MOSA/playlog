# CLAUDE.md

## プルリクエストのマージ
- **プルリクエストのマージはユーザーが行う。Claude はマージしない**
  - `gh pr merge`、GitHub API のマージ（`repos/<owner>/<repo>/pulls/<番号>/merge`）、GitHub 画面の操作のいずれも行わない
  - 計画（プラン）の承認や「PR を作って」という依頼は、マージの許可には含まれない
- Claude はプルリクエストの作成までを行い、PR の URL と CI の結果を伝えて止まる
- 安全装置として `.claude/hooks/block-dangerous-commands.sh` でもマージコマンドをブロックしている

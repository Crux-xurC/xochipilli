# xochipilli のタスク

tezcatl の agenda で管理する表です。下の表を tezcatl で開き、`:w replace #eigenvalue tasks` で印をIDに置き換えてから、
`task_table take` で取り込み（markdown パネルなら表の上で `t`）、task_table で `L` を押すと agenda（`C-c a`）に載ります。
agenda での変更は task_table の book に戻り、この文書へは task_table の `W` で戻します。

tezcatl のファイルの起点（`~/my_app`）から見たこの文書のパス：`no_nix/xochipilli/docs/ja/tasks.md`

Table: xochipilli_#eigenvalue

| id   | state | pri | task                                                                  | inner_id    |
|------|-------|-----|-----------------------------------------------------------------------|-------------|
| t-01 | DONE  | A   | ロジックの言語とビルド・テストの道具を決める                          | #eigenvalue |
| t-02 | NEXT  | A   | マイルストーンを確定する（連鎖あぼーんはM2、M1では投稿モデルにカラムだけ） | #eigenvalue |
| t-03 | TODO  | A   | core ↔ モジュールの取り決めの骨格（版の番号、「足すだけ」の規則）     | #eigenvalue |
| t-04 | TODO  | A   | 共通の投稿モデルの骨格（site + id の名前空間、必須項目、版の番号）    | #eigenvalue |
| t-05 | TODO  | A   | ルールのエントリの形（IDが主、定型の理由タグ、期限、版の番号）        | #eigenvalue |
| t-06 | TODO  | B   | 共用CEFの取り決め（版の文字列、複数の版の並置、探す部品の置き場所）   | #eigenvalue |
| t-07 | TODO  | B   | リスト用リポジトリのひな形の名前と中の構成                            | #eigenvalue |
| t-08 | TODO  | B   | ここまでをコミットして push する                                      | #eigenvalue |
| t-09 | NEXT  | C   | M0：pocaを共用CEFへ移す（2026-11-11 CEFを ~/.local/share/cef/ へ移しCMakeを向けた。残り：再ビルドして起動確認、libcefをコピーせず共用先から読む形） | #eigenvalue |
| t-10 | TODO  | C   | M0：判定とルールをどこで動かすかを試作で確かめる                      | #eigenvalue |

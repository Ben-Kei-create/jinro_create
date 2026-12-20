# サーバーとAPI

## ローカル検証

この環境に既存のNode v26.12.1を使用。npm install・外部ソフト導入は不要です。依存パッケージはありません。

```sh
node Server/server.js
```

既定は `127.0.0.1:8787` にだけ待ち受けます。Macアプリ／同じMac上のiPhoneシミュレータは `http://127.0.0.1:8787` を設定できます。HTTPを許可するのはループバックのみ。実機iPhoneや離れた参加者向けにそのまま使うURLではありません。

`PORT`, `HOST`, `DATA_FILE` で設定可能。`DATA_FILE`の既定は `Server/data/rooms.json`。ディレクトリ0700、ファイル0600で保存し、テンポラリファイルから置き換えます。状態には全役職・チャット・認証トークンを含むためGitに含めないでください。

```sh
node --test Tests/*.test.js
swiftc Jinro/Models.swift Tests/bridge-smoke.swift -o /tmp/jinro-bridge-smoke
/tmp/jinro-bridge-smoke Jinro/Resources/engine.js
```

## 遠隔利用に必要な未実施作業

1. Nodeを動かすサーバーの用意（既存サーバーでも可。ホスティング契約・登録は未実施）。
2. 永続ディスクを用意し、DATA_FILEを指定。単一プロセスで動かす。この実装は複数インスタンス共有DBには未対応。
3. ドメインと正規TLS証明書、HTTPSリバースプロキシを設定。プロキシからNodeのループバックへ転送し、Nodeポートを外部へ直接公開しない。
4. アクセストークンをプロキシのログに残さない。リクエスト・レスポンス本文も記録しない。
5. プロセス監視、ディスク容量監視、レート制限、バックアップと削除運用を決定。実参加者を使う前に実機と複数ネットワークで切断復帰・3時間失効をテスト。
6. アプリの接続先へそのHTTPS URLを設定。配布にはAppleの署名・TestFlight等の準備が別途必要。

サービス登録・ソフト導入・デプロイ・ファイアウォール設定変更は実行していません。無料枠での常時稼働や保存領域の永続性は提供者によって異なります。

## API v1

通信はUTF-8 JSON。応答は `Cache-Control: no-store`。認証付きリクエストは `Authorization: Bearer <token>` を使用。トークンをURLに入れません。

| メソッド | パス | 本文／応答 |
|---|---|---|
| GET | `/health` | `{ok:true,version:1}` |
| POST | `/rooms` | `{name,config}` → `{code,token,snapshot}` |
| POST | `/rooms/{code}/join` | `{name}` → `{code,token,snapshot}` |
| GET | `/rooms/{code}` | 本人用snapshot。ハートビート兼用 |
| POST | `/rooms/{code}/actions` | `{type,target?,text?,channel?}` → `{snapshot}` または `{closed:true}` |

エラーは4xx/5xxと `{error:"日本語の説明"}`。セッションコードは8桁の英数字、認証トークンとは別です。コードで待機中の部屋に参加できます。開始後の新規参加は禁止。再接続には保存した本人用トークンを使います。パスワード・アカウント・友達リストは未実装です。

操作：`start`, `vote`, `night`, `chat`, `spoken`, `pause`, `resume`, `advance`, `force`, `kick`, `leave`, `close`。設定と配布後のルールは固定です。`scenario` は専任GM・待機中限定（AppleのUIは1台モードのみ提供）。

- `vote` / `night`: targetは参加者ID。本人の生存・役職・時間帯・対象・確定済みかをサーバーで検証。
- `chat`: channelは `public`, `wolves`, `gm`。GMが個別送信する場合だけtargetを指定。本文は1000文字まで。
- `force`: 作成者限定。未投票を棄権、未行動を行動なしとして確定。クライアント側で確認を挟む。
- `resume`: 作成者限定。不在者を今回の停止対象から除外し、その席を残したまま進行。不在者本人が復帰すると除外を解除。
- `leave`: 明示的退室。作成者が退室したら最初の未退室者へ操作権を移譲。GM権限は移譲しない。
- `closed`: GM／作成者の終了または全員の明示的退室。メモは端末内に残る。

snapshotは全状態のコピーではありません。`myRole`, `infos`, `wolfNames`, チャネルごとのmessagesを本人用に射影します。全配役は専任GMまたはゲーム終了時だけplayers.roleに出します。作成者であってもGMなしでは他人の役職を取得できません。`revision`で応答の前後逆転を防ぎ、`serverNow`で表示時計のずれを補正します。期限・勝敗・能力の正しさはクライアントの表示に依存せずサーバーで判定します。

## 運用上の上限

1サーバー200部屋、1部屋5〜20参加者＋専任GM1人。チャット直近300件、進行記録直近500件を保持。簡易IP制限6000リクエスト／分、本文32KB。複数人が同一回線でもポーリングできる値です。大規模公開向けのアカウント管理、悪用対策、分散DB、暗号化されたバックアップ等は別途必要です。

3時間失効は最後の作成・参加・認証済み通信から計測し、約2秒ごとの掃除または次のリクエストで削除します。サーバー保存ファイルも更新します。古いバックアップに残ったデータはこの自動削除の対象外です。

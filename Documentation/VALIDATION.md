# 検証と既知の制約

## 環境

Xcode 27.2 / Apple Swift 6.4.2 / 既存Node v26.12.1。iPhone 18 Pro・iOS 27.2シミュレータ。
プロジェクト元の最低OS設定（iOS 27.2 / macOS 27.2）を維持しています。以前のOS向けの対応・検証は未実施です。

## 実行コマンド

```sh
# シミュレータ（外部の署名登録を行わないローカル署名）
xcodebuild -project Jinro.xcodeproj -scheme Jinro -configuration Debug \
  -destination 'generic/platform=iOS Simulator' CODE_SIGN_IDENTITY=- build

# iPhone向けReleaseコンパイル（実機への署名・配布は含まない）
xcodebuild -project Jinro.xcodeproj -scheme Jinro -configuration Release \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build

# Mac
xcodebuild -project Jinro.xcodeproj -scheme Jinro -configuration Debug \
  -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build

# ルールとHTTP API
node --test Tests/*.test.js

# AppleのJSエンジンとデータ変換
swiftc Jinro/Models.swift Tests/bridge-smoke.swift -o /tmp/jinro-bridge-smoke
/tmp/jinro-bridge-smoke Jinro/Resources/engine.js

# アプリの保存・復帰
swiftc Jinro/Models.swift Jinro/GameStore.swift Tests/store-smoke.swift -o /tmp/jinro-store-smoke
/tmp/jinro-store-smoke Jinro/Resources/engine.js

# アプリのURLSessionから実ローカルAPIへ接続
swiftc Jinro/Models.swift Jinro/GameStore.swift Tests/client-smoke.swift -o /tmp/jinro-client-smoke
node Tests/client-runner.js /tmp/jinro-client-smoke
```

テストは一時ファイル・一時ポートを使用。クライアント通信テストはセッションの永続保存を無効化し、本番用の参加情報を書き換えません。

ルール・HTTP APIの19件、表示条件（Swift）、JavaScriptCore、アプリ保存復帰、Swiftからの実API通信の各テストが成功しました。

## 自動テストの対象

- 13人／9人構成、不成立配役の拒否
- 本人以外への役職・占い結果の非配信、GM権限
- 狂人は人間と判定、自己対象・二重送信の拒否
- 初夜・護衛・連続護衛・襲撃・霊媒・勝敗
- 最終弁明と候補者以外の決選投票、2回同票、棄権
- 切断時の一時停止、残り時間と配役を維持した再開
- 待機中の参加、認証、全体チャット、サーバー再起動、3時間失効、全員退室
- 人狼会議：生存者は夜のみ送信、死者は将来のメッセージも閲覧可・送信不可、他役職とGMは受信不可。定型文も同じ制限
- チャットの自動送信先：夜の人狼だけ会議、それ以外は全体
- 夜の進行の非観測性：ある人の夜の行動で、他の全員の画面データ（ログ・票数表示を含む）が変化しない
- 表示条件：「気になる人を選ぶ」は一人一端末・夜・生存・村人・非GM・非停止時のみ。1台モードはチャットタブなし
- 1台モードの実GameStore：作成・占い・保護ファイル保存・新インスタンスへの復帰・停止／再開・削除
- 実GameStoreのURLSession：作成・参加・全体／人狼チャット・本人への占い結果・終了通知後のホーム復帰

## 画面で確認した範囲

iPhoneシミュレータでホーム、配役初期値、13人待機、役職配布、本人確認ゲート、本人のカード、占い対象の即時表示、確認後の結果表示、カードを隠す操作、ゲーム中のメモ画面と共有タイマー、下部の画面切替・広告枠を確認。再起動で同じセッションへ戻る保存処理はアプリ側テストでも確認。

最初の確認で見つけた下部タブの非表示を修正し、広告枠の上に常時表示する操作バーへ統一しました。1台モードの保存はKeychainのサイズ・署名への依存を避け、アプリ専用ファイルへ保存する方式に修正しました（iOSのファイル保護、0600）。オンラインの参加トークンはKeychainです。署名なしビルドではKeychainに保存できない場合があり、その場合は画面で通知します。

## 未検証・未対応

- 物理iPhone、実際のZoom併用、複数拠点・不安定回線での長時間プレイは未検証。
- 遠隔利用には別途HTTPSサーバーが必要。未デプロイ。ローカルAPIのテスト成功を遠隔利用の検証済みとはしていません。
- SDK未導入のため実広告・Googleテスト広告・広告クリックからの実復帰は未検証。アプリ自体の離画面では退室しない設計と状態保持をテスト。
- MacのネイティブUIはビルド確認が中心。署名・公証・配布は未実施。Mac広告SDKの選定は未着手。
- Android / Windowsクライアント、追加役職、課金、音声通話、録音、観戦席、アカウント、端末乗り換え、サーバー間の状態移行は未実装。
- 初夜の占いは自由選択。自動で人間を選ぶ初日占い等の追加ルールは未実装。
- 朝は15秒で議論へ進む（作成者の手動進行も可）。議論・投票・夜・弁明は開始前に設定可能。開始後の配役・時間設定変更は未対応。
- 発言順・投票順は登録順。並べ替え・ランダム化は未対応。投票順は表示用で、順番どおりの操作を強制しない。
- 途中開始は1台・GMあり限定。完全なログ／途中票の復元には対応しない。
- 夜の「気になる人を選ぶ」（一人一端末の生存村人のみ）は秘密画面内の選択だけ。送信・集計・公開・保存はしない（メモリのみ、朝で消去）。能力者の対象選択と同じ見た目にして、覗き見で役職を推測されにくくしている。
- 人狼のチャットタブには「人狼会議」の切替が表示されるため、チャット画面を覗かれると人狼と推測されうる（内容は他役職・GMへ配信されない）。
- 夜の時間切れで入力がそろっていない場合は既存ルールどおり朝へ進まず、役職名・人数を出さずに待機理由を表示する。この表示は1台モード初夜のみiPhone 18 Proシミュレータで確認、初夜以外・別設定は未確認。
- 1台モードでは、本人以外が別の名前を開く行為を技術的に防止できない。画面共有やスクリーンショットも防止保証なし。
- サーバーは単一プロセス・小規模向け。サービス運用、実機署名、プライバシー申告、AdMob同意管理は公開前に別途確認が必要。

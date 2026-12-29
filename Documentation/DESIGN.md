# デザイン素材

- ユーザー提供アイコン：`JinroNoYakai-icon.png`（1254×1254、RGB PNG、透過なし）。絵柄や余白を変えず、sipsで1024×1024へ縮小したものをAppIconへ設定。角丸は画像に焼き込まず、OSのマスクに任せます。
- 生成背景：`Jinro/Assets.xcassets/NightVillage.imageset/night-village.png`。内蔵image_genツールで作成、ローカルへコピー済み。外部SDK・APIキーは使用していません。
- 役職カード：生成背景＋役職別の独自イラスト・色・日本語をSwiftUIで描画。文言は画像に焼き込まないため読み上げ・文字拡大に対応可能。ホームの「役職カードを見る」で全6種を閲覧できます。
- ゲーム中の進行・チャット・メモ・設定・秘密画面・役職一覧の背景にも生成背景（NightVillage）を `SceneBackground(kind:)` で構図・彩度・ビネット・時間帯ティントを変えて活用（進行は昼夜で琥珀/濃紺、メモは暖かい暗セピア寄り、チャット/設定/秘密画面は上寄せの静かな広間調）。
- 追加の画像生成（朝・メモ・広間用の別イラスト）を試みましたが、画像生成APIが HTTP 500（INTERNAL）を返したため未作成です。
- 下部タブ：進行=hourglass、チャット=bubble.left.and.text.bubble.right、メモ=book.closed、設定=gearshape（選択中は塗りつぶし＋金色）。Liquid Glassのカプセル型バー。1台モードではチャットタブを表示しない。
- 下部ナビゲーション・6役職・昼夜・参加者・秘密情報・投票・記録などは、1点ずつ生成した独自PNGイラストへ変更。矢印・チェック・警告など、標準の操作・状態記号だけをSF Symbolsとして残します。
- 朝は金色の地平線アイコンと明るさを抑えた琥珀色、夜は月と濃紺で識別。文字でも日数・時間帯を表示。
- 襲撃は深紅のオーバーレイと紋章。効果音は外部素材を使わず合成した短い低音。初期オフ。音声収録・音声通話・マイク利用はありません。

生成プロンプト（内蔵ツール）：

> Use case: stylized-concept. Asset type: portrait background illustration for a sophisticated Japanese werewolf tabletop companion app, reused as role card atmosphere. A remote medieval village at night, tiny dark silhouettes of steep rooftops and a pine forest along the bottom fifth, a pale aged-silver crescent moon in the upper third with very restrained deep crimson atmospheric halo. Vast charcoal black and desaturated midnight blue negative space in center for legible UI text. Moody engraved print texture, elegant, cinematic, quiet, beautifully crafted. Minimal detail, not busy, no characters, no wolves, no lettering, no border, no logos, no watermark. Portrait 2:3 composition, low contrast and very dark.

スクリーンショット：`Documentation/Screenshots/`。役職一覧は見本です。通常ゲームの秘密画面を公開素材へ混ぜないでください。

## 日本語の書体と独自アイコン

見出し・役職名は端末内のヒラギノ明朝（HiraMinProN-W3/W6）、本文・入力欄はヒラギノ角ゴシック（HiraginoSans-W3）を使用。未収録の環境では標準フォントにフォールバックし、文字サイズの設定に追従します。フォントファイルの追加配布・インストールは行いません。

24点の独自アイコンは古金色・象牙色・深紅・濃紺を基調にした透過PNG。内蔵image_genで個別に生成し、必要な図柄を修正しています。最終素材は `Jinro/Assets.xcassets/` の各imagesetへ保存。生成プロンプトと元ファイル名は [icon-generation.json](icon-generation.json) に記録しています。画像内にUI文言を焼き込まず、名称は別の日本語テキストで表示します。

選択中のタブは画像だけに頼らず、背景・文字の太さでも示します。役職カードは本人確認の後だけ配役を表示し、メモの入力欄とチャット本文は読みやすさを優先します。

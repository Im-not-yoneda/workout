# 筋トレコーチ

個人利用向けの、iOS 17以降対応・ローカルファーストの筋トレ記録アプリです。

## 現在実装されている機能

- SwiftUI + SwiftDataによるiPhoneアプリ
- 編集可能な器具と重量刻み
- 固定重量のダンベル/マシン向け選択可能重量
- 任意名称・対象部位の複数メニューテンプレート
- 種目ライブラリの追加・編集・非表示
- 45/60/90分、カスタム、時間制限なしでの開始
- 重量、回数、RIR、任意メモのセット記録
- 前回記録の表示
- 前回の回数帯とRIRを使ったルールベース重量提案
- セット完了後の自動休憩タイマー
- 休憩の15秒短縮/延長とローカル通知
- 経過時間、残り時間、完走見込み
- 超過時に必須種目を保護した削減候補
- 中断後の進行中セッションと休憩時刻の復元
- 完了したトレーニングの履歴

ウォームアップセットは記録対象外です。

## 起動方法

1. [MuscleCoach.xcodeproj](./MuscleCoach.xcodeproj) をXcodeで開く
2. `MuscleCoach` schemeと任意のiPhone Simulatorを選択する
3. Runする

コマンドラインでのビルド例:

```sh
xcodebuild \
  -project MuscleCoach.xcodeproj \
  -scheme MuscleCoach \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/MuscleCoachDerivedData \
  CODE_SIGNING_ALLOWED=NO \
  build
```

## テスト

`MuscleCoachTests/WorkoutRulesTests.swift` に次のルールテストがあります。

- セット・休憩・種目間移動を含む時間予測
- 回数帯上限と目標RIR達成時の増量
- 回数帯下限未達時の減量
- 回数帯途中での重量維持
- 残り時間超過の判定

## 次の実装候補

1. HealthKitの体重・睡眠読み取り
2. 当日の疲労・筋肉痛・関節痛チェックイン
3. 2〜4週間の部位別ハードセットと進捗集計
4. 週次ルールベースフィードバック
5. JSON/CSVエクスポート

全体方針と後続機能は [DESIGN.md](./DESIGN.md) を参照してください。

# 筋トレ管理アプリ MVP設計書

更新日: 2026-07-20  
対象: iPhone / SwiftUI / SwiftData / HealthKit / UserNotifications

## 0. 結論

このアプリは、最初から生成AIを必須にせず、次の3層に分けて作る。

1. **記録・計測層**: セット、RIR、休憩、所要時間、HealthKit由来の回復データを正確に記録する
2. **決定ルール層**: 漸進性、時間予測、安全制約、メニューの増減を再現可能なルールで決める
3. **AI説明層**: ルール層の計算結果を受け取り、理由の要約、候補の順位付け、自然な週次フィードバックを生成する

MVPの成立条件は、AIやネットワークがなくても、記録、タイマー、時間内に収める提案、週次の定型フィードバックが使えることとする。AI連携は同じ入出力インターフェースの別実装として後から追加する。

推奨する初期条件は以下。

- Deployment Target: **iOS 17以降**（SwiftDataを素直に利用するため）
- 端末: iPhoneのみ、縦画面を優先
- 単位: kgを既定値とし、将来lbへ拡張可能にする
- 保存: SwiftDataによる端末内保存
- HealthKit: 読み取り専用。取得値はHealthKitを原本とし、アプリには日次集計キャッシュだけを保持
- 通知: リモートPushではなくローカル通知。休憩終了を通知する
- AI: 最初はルールベース実装。外部AIのAPIキーはアプリに埋め込まない

---

## 1. 要件の不足・確認すべき点

### 確定した要件（2026-07-20）

| 項目 | 決定 |
|---|---|
| 対応OS | iOS 17以降 |
| ウォームアップ | アプリには記録しない。セット数、時間、ハードセット集計の対象外 |
| 器具と重量刻み | アプリの設定画面で追加・編集・無効化でき、種目単位で上書き可能 |
| 分割法 | PPL固定にせず、任意の名前・対象部位・種目を持つ複数テンプレートを作成可能 |
| AI | まずルールベース版を完成させ、外部AI連携は後続 |

### 未確定部分に対するMVP初期値

| 項目 | MVP初期値 |
|---|---|
| ハードセットの定義 | `完了済み・通常ワークセット・RIR 0〜4` を対象とし、主働筋だけ1セット加算 |
| 痛みがある場合 | 関節痛4〜5なら負荷増加を禁止し、中止または痛みのない代替のみ提示 |
| 時間枠 | 「トレーニング開始」を押してから終了まで。記録しないウォームアップ時間は含めない |
| 失敗/ドロップ/左右別種目 | セット種別と任意メモで保持し、高度な入力UIは後回し |
| データ書き出し | MVP後半にJSON/CSVエクスポート。iCloud同期は後続 |
| アクセシビリティ | システム外観とDynamic Typeに追従し、主要操作にVoiceOverラベルを付与 |

### 追加すべき要件

- **セット種別**: 通常ワーク、ドロップ、失敗/中断を区別する。ウォームアップは入力しない。
- **記録の訂正**: セット完了後も重量・回数・RIR・完了時刻を修正できる。
- **途中終了と再開**: 電話、アプリ終了、端末ロック後も進行状態を復元できる。
- **単位と丸め**: kg/lb、ダンベル片手表記、マシン固有の段階、プレート刻みを扱う。
- **履歴の削除/復元確認**: 誤記録を削除できるが、確認ダイアログを出す。
- **HealthKitデータなしの扱い**: 未記録、限定共有、読み取り不許可をアプリが完全には区別できない前提で、機能を止めない。
- **AI障害時の代替**: オフライン、タイムアウト、不正なレスポンス時はルールベース案をそのまま表示する。
- **安全表示**: 痛みや回復に関する表示は診断ではないことを明記し、鋭い痛み、悪化、持続する痛みでは運動中止と専門家への相談を促す。
- **説明可能性**: 提案と週次判定に、入力期間、採用した根拠、欠損データ、ルール/モデルのバージョンを残す。

### MVPでは明示的に対象外とするもの

- Apple Watchアプリ
- 写真、姿勢、体形の画像解析
- SNS、ランキング、他ユーザーとの共有
- HealthKitへのワークアウト書き込み
- 自動的な医学的判断、怪我の診断
- AIによる完全自由形式のメニュー生成
- 複数端末同期、Web版、トレーナー向け管理画面

---

## 2. MVPの画面一覧とユーザーフロー

### 画面一覧

| # | 画面 | 主な役割 |
|---|---|---|
| 1 | 初回設定 | 目的、優先部位、経験、単位、器具、HealthKit/通知権限を段階的に設定 |
| 2 | ホーム | 今日の候補、直近記録、回復状況、週次概要、「開始」ボタン |
| 3 | 当日チェックイン | 利用可能時間、疲労、筋肉痛、関節痛、栄養達成度を少ない操作で入力 |
| 4 | 今日のメニュー確認 | 種目、セット、目標重量/回数/RIR、休憩、予測時間、理由、代替を確認・編集 |
| 5 | ワークアウト進行 | 現在セット、前回実績、入力ステッパー、セット完了、休憩、残り時間、完走見込み |
| 6 | 種目選択/代替 | 部位・器具で検索し、混雑や痛みのための代替種目へ置換 |
| 7 | 終了サマリー | 実績、予定との差、PR、部位別セット、所要時間、任意メモ |
| 8 | 履歴 | セッション一覧、詳細、種目別推移、記録訂正 |
| 9 | 週次フィードバック | 筋量増加の確度、根拠、欠損、次週アクションを表示 |
| 10 | テンプレート/種目 | 任意分割のメニュー、種目マスター、器具、代替、重量刻みを編集 |
| 11 | 設定/データ | HealthKit状態、通知、単位、AI同意、エクスポート、免責表示 |

### 中心となるユーザーフロー

```mermaid
flowchart TD
    A["ホーム"] --> B["利用可能時間と当日状態を入力"]
    B --> C["ルールエンジンがベースメニューを調整"]
    C --> D["今日のメニューと理由を確認"]
    D --> E["ワークアウト開始"]
    E --> F["前回値を初期表示してセット記録"]
    F --> G["セット完了で休憩タイマー開始"]
    G --> H{"残り時間で完走可能か"}
    H -->|可能| F
    H -->|超過見込み| I["優先度の低いセット削減案"]
    H -->|余裕あり| J["追加候補"]
    I --> F
    J --> F
    F --> K["終了サマリー"]
    K --> L["履歴・週次集計へ反映"]
```

### ワークアウト中の操作原則

- 重量・回数・RIRは前回または提案値で初期化し、変更がなければ「完了」1タップで保存する。
- 重量と回数は大きな `− / +`、RIRは0〜5の選択肢で入力する。
- セット完了と同時に `completedAt` を保存し、休憩タイマーを開始する。
- 残り秒数は永続化せず、`restStartedAt` と `plannedRestEndAt` から再計算する。
- アプリがバックグラウンドでもローカル通知が鳴る。復帰時は現在時刻から状態を復元する。
- 「通知を許可しない」場合も、前面表示のタイマーと触覚で利用できる。

---

## 3. データモデル案

### 関係図

```mermaid
erDiagram
    USER_PREFERENCE ||--o{ EQUIPMENT : enables
    EXERCISE ||--o{ EXERCISE_MUSCLE : targets
    EXERCISE ||--o{ EXERCISE_ALTERNATIVE : has
    WORKOUT_TEMPLATE ||--o{ TEMPLATE_EXERCISE : contains
    EXERCISE ||--o{ TEMPLATE_EXERCISE : references
    WORKOUT_SESSION ||--o{ SESSION_EXERCISE : contains
    EXERCISE ||--o{ SESSION_EXERCISE : references
    SESSION_EXERCISE ||--o{ SET_RECORD : contains
    WORKOUT_SESSION ||--o| READINESS_CHECKIN : starts_with
    WORKOUT_SESSION ||--o| WORKOUT_SUMMARY : produces
    WEEKLY_REVIEW ||--o{ REVIEW_EVIDENCE : explains
```

### SwiftDataで永続化する主要モデル

#### `UserPreference`

- `id: UUID`
- `weightUnit: WeightUnit`
- `defaultAvailableMinutes: Int?`（初期60）
- `preferredTrainingTime: TimeOfDay?`（朝は好みであり制約ではない）
- `priorityMuscles: [MuscleID]`
- `experienceLevel: ExperienceLevel`
- `lastSelectedTemplateID: UUID?`
- `aiDataSharingConsent: Bool`
- `createdAt`, `updatedAt`

#### `Equipment`

- `id`, `name`, `category`
- `isAvailable`
- `minimumIncrementKg`
- `selectableWeightsKg: [Double]?`（固定段階のマシンやダンベルに利用）
- `notes`

器具は設定画面からユーザーが追加・編集・無効化できる。将来、複数ジムを使い分ける必要が出た場合は `EquipmentProfile` を追加する。

#### `Exercise`

- `id`, `name`, `normalizedName`
- `category: compound | isolation`
- `movementPattern`
- `equipmentID`
- `primaryMuscles: [ExerciseMuscle]`
- `secondaryMuscles: [ExerciseMuscle]`
- `recommendedRepLower`, `recommendedRepUpper`
- `defaultRestSeconds`
- `minimumIncrementKgOverride?`（未設定なら器具側の値を利用）
- `isUnilateral`
- `isArchived`

#### `ExerciseAlternative`

- `sourceExerciseID`, `alternativeExerciseID`
- `reason: samePattern | equipment | discomfort`
- `priority`
- `notes`

#### `WorkoutTemplate`

- `id`, `name`, `sortOrder`
- `targetMuscleIDs: [MuscleID]`
- `tags: [String]`（例: Push、胸、上半身、短時間）
- `estimatedMinutes?`
- `isActive`
- relationship: `[TemplateExercise]`

テンプレート名と対象部位は自由入力/選択式とし、特定の分割法enumには閉じ込めない。同時に複数テンプレートを保持し、複製、並べ替え、種目差し替えを可能にする。例として「胸」「背中」「腕・肩」と「Push」「Pull」「Legs」を併存できる。

#### `TemplateExercise`

- `exerciseID`, `orderIndex`
- `plannedSets`, `repLower`, `repUpper`, `targetRIR`
- `restSeconds`
- `priority: must | should | optional`
- `timeCutPriority`（時間不足時に削る順番）

#### `WorkoutSession`

- `id`, `startedAt`, `endedAt?`
- `status: planned | active | paused | completed | abandoned`
- `templateID?`
- `availableMinutes?`
- `predictedDurationSeconds`
- `actualDurationSeconds?`
- `proposalSource: manual | rules | rulesAndAI`
- `proposalVersion`
- `sessionNotes?`
- relationship: `[SessionExercise]`

#### `SessionExercise`

- `id`, `sessionID`, `exerciseID`, `orderIndex`
- `status: planned | active | completed | skipped`
- `skipReason?`
- `plannedSets`, `plannedRepRange`, `plannedWeightKg?`, `plannedRIR`
- `plannedRestSeconds`
- `selectionReason`
- `timeCutPriority`
- relationship: `[SetRecord]`

#### `SetRecord`

- `id`, `sessionExerciseID`, `setIndex`
- `kind: work | drop | failureAttempt`
- `status: planned | completed | skipped`
- `weightKg`（内部保存はkgへ統一）
- `repetitions`
- `rir: Int?`（0〜5。未入力とRIR 0を区別）
- `completedAt?`
- `restStartedAt?`, `plannedRestEndAt?`, `restEndedAt?`
- `actualRestSeconds?`
- `painNote?`, `formNote?`
- `isPersonalRecord`

「セット数」は独立した実績値ではなく、完了した `SetRecord` の件数から算出する。これにより途中終了やセット追加でも矛盾しない。

#### `ReadinessCheckin`

- `id`, `sessionID?`, `recordedAt`
- `overallFatigue: Int`（1〜5）
- `muscleSorenessByMuscle: [MuscleID: Int]`
- `jointPain: Int`（1〜5）
- `painLocations: [BodyArea]`
- `nutritionTarget: notSet | missed | partial | achieved`
- `notes?`

#### `DailyHealthSummary`

HealthKitの原本を複製するのではなく、表示と判定に使う日次集計キャッシュ。

- `date`（ローカルカレンダーの日付）
- `bodyMassKg?`, `bodyFatPercent?`, `leanBodyMassKg?`
- `sleepMinutes?`, `sleepStart?`, `sleepEnd?`
- `restingHeartRateBpm?`
- `heightMeters?`
- 各値の `sourceName?`, `sampleDate?`
- `syncedAt`

#### `WeeklyReview`

- `periodStart`, `periodEnd`, `generatedAt`
- `muscleGainConfidence: low | medium | high | insufficientData`
- `ruleMetricsJSON`（型付きDTOをJSON保存する場合はschemaVersion必須）
- `summaryText`, `nextActions`
- `generationSource: rules | rulesAndAI`
- `ruleVersion`, `promptVersion?`, `modelName?`
- relationship: `[ReviewEvidence]`

#### `ReviewEvidence`

- `metricKey`
- `displayLabel`
- `valueText`
- `trend: up | flat | down | unknown`
- `period`
- `dataQuality: good | partial | insufficient`

### 値型として扱うもの

- `Muscle`, `BodyArea`, `WeightUnit`, `SetKind`, `ExerciseCategory`, `SessionStatus`
- `MenuProposalDTO`, `WeeklyMetricsDTO`, `SafetyFlag`, `TimeForecast`
- AIレスポンスは永続モデルへ直接デコードせず、`Codable` DTO → 検証 → ドメイン型の順に変換する。

### データ整合性ルール

- 重量は内部的にkgで保存し、表示時だけ変換する。
- RIRは0〜5のみ。未入力と0を区別する。
- 回数と重量は負数不可。上限値を設け、異常入力は確認する。
- `completed` セットには完了時刻が必要。
- セッション削除時は関連する実施種目とセットをcascade削除する。
- 種目マスターは履歴参照がある場合に物理削除せずarchiveする。
- 日付集計は端末のCalendar/TimeZoneを明示し、海外移動でも元セッション時刻を保持する。

---

## 4. HealthKit取得データと手入力データ

### 読み取り候補

| データ | HealthKit type | MVP | 注意点 |
|---|---|---:|---|
| 体重 | `bodyMass` | 必須 | 最新値だけでなく7/28日移動平均を利用 |
| 睡眠 | `sleepAnalysis` | 必須 | 複数デバイス・重複区間を考慮して集計 |
| 体脂肪率 | `bodyFatPercentage` | 任意 | 体組成計が記録している場合のみ。日々の誤差が大きい |
| 除脂肪体重 | `leanBodyMass` | 任意 | 対応機器/アプリ由来の値がある場合のみ |
| 安静時心拍数 | `restingHeartRate` | 任意 | Apple Watch等のデータがなければ取得不能 |
| 身長 | `height` | 任意 | 頻繁な更新は不要。最新値を利用 |
| ウエスト | `waistCircumference` | 後続 | HealthKitに存在するが記録が少ないため手入力も残す |

### アプリ内で手入力するもの

- 各ワークセットのRIR
- 全身疲労、部位別筋肉痛、関節痛
- 痛みの場所と任意メモ
- タンパク質/カロリー目標の達成度（栄養の詳細値まではMVP対象外）
- HealthKitにない、または継続取得できない周径
- フォーム、体調、混雑、種目変更理由
- HealthKitが利用できない場合の任意の体重入力（入力元を `manual` として区別）

### 権限・設定

1. Xcode Targetで **HealthKit capability** を追加する。
2. `Info.plist` に `NSHealthShareUsageDescription` を設定する。例: 「体重と睡眠などの傾向を、トレーニング提案と回復状況の表示に利用します。」
3. 読み取り専用なので `requestAuthorization(toShare: [], read: readTypes)` とする。
4. 将来HealthKitへ書き込む場合だけ `NSHealthUpdateUsageDescription` と書き込み権限を追加する。
5. `HKHealthStore.isHealthDataAvailable()` を先に確認する。
6. 権限は初回起動直後に一括要求せず、連携の利点を説明した画面からユーザー操作で要求する。

### 権限状態の重要な制約

HealthKitはプライバシー保護のため、アプリから読み取り許可/拒否を完全には判定できない。拒否された型へのクエリは、単にデータがないように見える場合がある。そのためUIは「拒否されました」と断定せず、次の状態で扱う。

- HealthKit非対応
- 権限リクエスト前
- リクエスト済み・データあり
- リクエスト済み・現在データなし（設定または記録状況を確認できる導線を表示）
- 同期エラー

### 同期方針

- MVPはアプリ起動時、foreground復帰時、手動更新時に直近35日を同期する。
- 週次判定では最低28日を参照し、初回のみ必要範囲を遡る。
- 体重等は最新サンプルと移動平均を取得する。
- 睡眠は同一時間帯の重複サンプルを単純加算せず、ソースと区間を正規化する。
- バックグラウンド更新は実行時刻が保証されないため、MVPの正しさを依存させない。
- シミュレータだけで完了とせず、Healthアプリにデータがある実機で、全許可・一部許可・拒否・データなしを確認する。

---

## 5. AIとアプリ側ルールの切り分け

### アプリ側で必ず決定するもの

| 項目 | 決定方法 |
|---|---|
| ハードセット数 | 完了済みワークセットとRIRから決定論的に集計 |
| 推定1RM | バージョン固定した式で計算し、式と対象セット条件を表示 |
| 時間予測 | 履歴中央値 + 予定休憩 + セット実行時間 + 種目移動時間 |
| 重量の丸め | 利用器具の最小刻みに合わせる |
| 時間不足時の削減 | `must` を保護し、`optional` → `should` の順で削る |
| 安全制約 | 痛み、急な負荷増、極端なボリューム増に上限/禁止ルールを適用 |
| データ欠損判定 | 必要期間と最低サンプル数で判定 |
| AI出力検証 | 種目ID、重量、セット数、RIR、時間、器具、安全制約を再検証 |

### AIに任せてよいもの

- 複数の妥当な代替メニューの順位付け
- 計算済み根拠を読みやすい文章へ要約
- ユーザーの優先部位や過去の好みに応じた説明表現
- ルール範囲内で、追加候補や削減候補の理由を提示
- 週次指標間の関連について「可能性」として仮説を提示

### AIに任せないもの

- 怪我、病気、回復状態の診断
- 記録に存在しない数値の推測や捏造
- アプリ側上限を超える重量・ボリュームの強制
- 利用不能な器具や禁止した種目の採用
- HealthKit権限や安全ルールの変更
- AIの文章だけを根拠にした筋量増加の断定

### ローカル提案ルール v1

1. ユーザーが選択した任意テンプレート、または対象部位が一致するテンプレートから、使用可能な器具の種目だけを候補にする。分割法の固定周期は前提にしない。
2. 関節痛が4以上の部位に関係する種目は負荷増加しない。痛みのない代替がなければ除外する。
3. 前回、全ワークセットで回数帯上限かつ目標RIR以上を達成した場合、器具の最小刻みで増量候補を出す。
4. 回数帯未達またはRIR 0が続いた場合、重量維持または1刻み減を候補にする。
5. 部位別ボリュームは直近2〜4週の本人実績を基準にし、1週で急増させない。
6. 睡眠や疲労が悪い場合は、主要種目を残して追加/任意セットを先に減らす。HealthKit単独では中止を決めない。
7. 予測時間を超える場合は、優先度が低いセット、次に低優先種目の順で削る。
8. 余裕時間がある場合のみ、優先部位の追加セットをボリューム上限内で提示する。

### 代表指標

- **ハードセット**: MVPでは `work` かつ完了、RIR 0〜4。主働筋に1を加算。記録しないウォームアップと、ドロップ/失敗セットは初期集計から除外する。補助筋の0.5換算は解釈が増えるため後続。
- **推定1RM**: 例としてEpley式。RIR補正を使う場合は `reps + RIR` を推定限界回数として別系列にし、実測推移と混ぜない。高回数セットは信頼度を下げる。
- **漸進性**: 同種目の重量、回数、RIR補正パフォーマンス、総レップ数を4週トレンドで評価する。
- **体重傾向**: 単日の増減ではなく7日移動平均を比較する。
- **筋量増加の確度**: パフォーマンス上昇、体重トレンド、体脂肪率/周径、十分な刺激、欠損率を組み合わせる。単一指標で高判定にしない。

筋量増加の確度には必ず「観測データからの推定であり、筋肉量を直接測定した診断ではない」と表示する。

---

## 6. 構成案

### A. ローカル保存のみで始める構成（MVP推奨）

```mermaid
flowchart LR
    UI["SwiftUI"] --> VM["Feature / ViewModel"]
    VM --> UC["Use Cases"]
    UC --> RE["Rule Engine"]
    UC --> RP["Repository Protocols"]
    RP --> SD["SwiftData"]
    UC --> HP["HealthDataProviding"]
    HP --> HK["HealthKit read-only"]
    UC --> NP["NotificationScheduling"]
    NP --> UN["UserNotifications"]
```

利点:

- 個人データが端末外へ出ない
- オフラインで確実に動く
- API費用、認証、サーバー運用が不要
- ルールとタイマーのテストが容易

制約:

- 自然文フィードバックの柔軟性が低い
- 端末紛失時の復元と複数端末同期がない
- ルール更新にはアプリ更新が必要

### B. AI連携用バックエンドを追加する構成

```mermaid
flowchart LR
    APP["iPhone app"] -->|"同意済み最小集計値 / TLS"| API["App backend"]
    API --> AUTH["Authentication"]
    API --> VALIDATE["Schema + safety validation"]
    VALIDATE --> LLM["AI provider"]
    LLM --> VALIDATE
    VALIDATE -->|"構造化提案"| APP
    APP --> LOCAL["Local rule validation"]
    LOCAL --> UI["提案と根拠を表示"]
```

バックエンドを置く理由:

- AI APIキーをiPhoneアプリに埋め込まない
- 送信スキーマ、プロンプト、モデル、レート制限をサーバー側で管理する
- AI出力をJSON Schemaで検証し、不正値を遮断する
- 監査に必要なバージョン情報だけを記録できる

送信する情報は、原則として次のような最小集計値にする。

- 匿名の種目ID/カテゴリ、直近2〜4週のセット集計、パフォーマンス傾向
- 睡眠時間の傾向、体重の移動平均差、疲労スコア
- 今日の時間枠、器具、優先部位、安全フラグ

氏名、生年月日、HealthKitの生サンプル、自由記述メモは初期状態では送らない。痛みメモなど自由記述を送る場合は別の明示同意が必要。

### 交換可能にするプロトコル

```swift
protocol MenuSuggestionGenerating {
    func suggest(input: MenuSuggestionInput) async throws -> MenuProposal
}

protocol WeeklyReviewGenerating {
    func generate(input: WeeklyReviewInput) async throws -> WeeklyReviewDraft
}
```

- MVP: `RuleBasedMenuSuggestionGenerator`
- AI追加後: `HybridMenuSuggestionGenerator`（ローカル計算 → API説明 → ローカル再検証）
- テスト: `StubMenuSuggestionGenerator`

---

## 7. 実装の優先順位

### Phase 0: プロジェクト基盤

- iOS 17+ SwiftUIプロジェクト
- Feature単位のディレクトリと依存方向を定義
- SwiftData `ModelContainer` とschema version方針
- 単体テストターゲット、UIテストターゲット
- `Clock`、通知、HealthKit、提案生成をprotocol化
- 種目マスターのseed JSONを用意

完了条件: 空のアプリが起動し、SwiftDataのin-memory構成でテストできる。

### Phase 1: 記録の縦切り実装

- 種目マスター、テンプレート、セッション、セットのモデル
- 任意名・任意部位の複数テンプレート作成/編集/複製
- 器具と重量刻みの設定、種目単位の上書き
- セッション開始 → 1セット記録 → 終了 → 履歴表示
- 前回値の初期表示、訂正、途中終了

完了条件: HealthKitやAIなしで1回分のトレーニングを正しく保存・再表示できる。

### Phase 2: 休憩・全体タイマー

- セット完了時の自動休憩
- 延長/短縮/スキップ
- ローカル通知の許可と予約・取消・再予約
- バックグラウンド/強制終了後の時刻ベース復元
- 経過時間、残り時間、現在進捗

完了条件: 端末ロックを挟んでも通知と実休憩時間が破綻しない。

### Phase 3: 時間予測

- 初期ヒューリスティック: 1セット45秒、種目移動90秒、設定休憩の合計
- 履歴が3回以上ある要素は中央値へ置換
- 完走見込みをセット完了ごとに再計算
- `must/should/optional` に基づく削減、追加候補

完了条件: 45/60/90分と未設定で提案が作られ、時間超過時に主要種目を保護できる。

### Phase 4: HealthKit

- 説明画面、HealthKit capability、read authorization
- 体重と睡眠を必須スコープとして取得
- 体脂肪率、安静時心拍、身長はデータがあれば表示
- 日次集計キャッシュと手動更新
- 一部許可/拒否/データなし/限定期間の表示

完了条件: 実機で許可パターン別にクラッシュせず、欠損時も提案が動く。

### Phase 5: ルールベース次回提案

- ダブルプログレッション
- 器具の重量刻み
- 痛み/疲労/時間/器具フィルター
- 直近2〜4週のボリュームと前回実績
- 提案理由と代替案

完了条件: 同じ入力から同じ提案が得られ、全提案が安全・時間・器具制約を満たす。

### Phase 6: 週次フィードバック

- 部位別ハードセット、種目別推定1RM、漸進性
- 体重/睡眠/疲労のトレンド
- データ品質と筋量増加確度
- 次週アクションを定型文で生成

完了条件: 根拠をタップして元記録/計算期間を確認でき、データ不足時に断定しない。

### Phase 7: AIバックエンド（MVP後またはMVP最後）

- 明示同意画面と送信プレビュー
- 最小集計DTO、バックエンド認証、レート制限
- 構造化レスポンス、タイムアウト、再試行、fallback
- AI出力に対するローカル制約の再検証
- プロンプト/ルール/モデルのバージョン記録

完了条件: AI停止時も全コア機能が動き、AIが不正な重量や種目を返しても採用されない。

### 推奨ディレクトリ

```text
App/
Core/
  Domain/
  Persistence/
  HealthKit/
  Notifications/
  Rules/
  AI/
Features/
  Onboarding/
  Home/
  Readiness/
  WorkoutPlan/
  ActiveWorkout/
  History/
  WeeklyReview/
  Settings/
Resources/
  ExerciseSeed.json
Tests/
```

### 最低限必要なテスト

- ハードセット集計と部位割当
- 推定1RM、移動平均、期間境界
- 重量刻みの丸め
- 痛みフラグ時に増量しないこと
- 時間不足時にmustセットを先に削らないこと
- セット完了/取消時の通知予約整合性
- 日付変更、タイムゾーン変更、バックグラウンド復帰
- HealthKitデータの重複、欠損、一部期間のみ
- SwiftData migrationとcascade/archive
- AI DTOの範囲外値、未知の種目ID、欠損フィールド拒否

---

## 8. 次の進め方

### 設計確定後の実装提案

主要方針は確定したため、以下の順で実装へ進められる。

1. XcodeプロジェクトとSwiftData schemaを作る
2. 最小限の種目seed、自由編集できる器具設定、任意分割テンプレート機能を入れる
3. 「セッション開始 → セット記録 → 休憩 → 終了 → 履歴」の縦切りを完成させる
4. 実機でタイマー通知を確認する
5. HealthKitの体重・睡眠読み取りを追加する
6. 時間予測とルールベース提案を追加する
7. 週次フィードバックを追加する
8. 必要性とデータ共有範囲を確認してAIバックエンドを追加する

最初の実装単位は、画面をすべて仮組みすることではなく、実際にジムで1セッションを最後まで記録できる縦切りにする。

---

## 参考（Apple公式）

- [Authorizing access to health data](https://developer.apple.com/documentation/HealthKit/authorizing-access-to-health-data)
- [Setting up HealthKit](https://developer.apple.com/documentation/HealthKit/setting-up-healthkit)
- [HKQuantityTypeIdentifier](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier)
- [SwiftData](https://developer.apple.com/documentation/swiftdata/)
- [Scheduling a notification locally from your app](https://developer.apple.com/documentation/UserNotifications/scheduling-a-notification-locally-from-your-app)

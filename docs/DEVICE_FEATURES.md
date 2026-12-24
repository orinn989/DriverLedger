# Device features

All device integrations remain in the app target; permission prompts occur only after the relevant user action. The app stays usable with typed entry and local data when a permission or network service is unavailable.

| Feature | Entry point | Permission and behavior |
| --- | --- | --- |
| Vietnamese speech | Trip editor → route field menu → Đọc tiếng Việt → Bắt đầu ghi âm | Requests speech and microphone permission, prefers on-device Vietnamese recognition, otherwise uses Apple's authorized service. Recording stops on dismissal, backgrounding or after 55 seconds. The editable transcript is applied only after confirmation; no audio file is retained |
| Map search | Trip editor → route field menu → Tìm trên bản đồ | Uses Apple Maps network search without requesting location. Only Dùng vị trí hiện tại requests when-in-use location; the request is one-shot, cancellable and timed out. Selected address text fills the route field |
| Deadline reminders | Vehicle detail → deadline → Nhắc trước 7 ngày | Explicitly requests notification authorization. Schedules at 08:00 Vietnam time seven days before the deadline, or once shortly after opt-in when the advance date has passed but the deadline is still current. At most 60 reminders. Editing, handling or deleting a deadline updates/cancels opted-in reminders. Notifications use generic text without plates or money amounts |
| CSV export | Settings → Xuất báo cáo CSV | User chooses the period and save location through Files. UTF-8 CSV includes Vietnamese amounts/dates, quoted fields and formula-neutralized user text. Demo files are labeled. CSV is a report, not a restorable backup |
| Optional app lock | Settings → Quyền riêng tư và khóa sổ | Enabling/disabling requires device-owner authentication. Backgrounding locks an enabled ledger. Authentication may use Face ID, Touch ID or device passcode. The app stores only the preference, not authentication secrets. Root views and editing sheets hide protected content while locked/inactive; exported files are outside this UI lock |

The shared project contains Vietnamese purpose strings for microphone, speech recognition, when-in-use location and Face ID. UserDefaults access remains app-only preference storage under the existing privacy manifest reason. Speech/map services can use Apple's network; this must be reflected in release privacy disclosures instead of claiming every optional feature is offline.

## Device verification still required

On a real iPhone, test allow/deny/restricted permission states; Vietnamese speech with and without on-device support; microphone interruption/backgrounding; map lookup without location permission; notification delivery after app termination and deadline renewal; Files export/cancellation; and lock/unlock/cancellation with a sheet open. Simulator build success does not certify hardware authorization or actual background delivery.

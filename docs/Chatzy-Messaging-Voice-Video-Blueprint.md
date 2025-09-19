# Chatzy Messaging + Voice/Video Calling Implementation Blueprint

Version: 1.0  
Last updated: 2025-09-17

This document outlines how to implement 1:1 and group messaging, plus voice and video calls in Chatzy using your existing stack: Flutter, Firebase (Auth, Firestore, Storage, Messaging, Functions), and Agora RTC. It maps to the current codebase and lists required configuration, backend functions, data models, native setup, and phased milestones. No code changes are made by this document.

------------------------------------------------------------
1) Current Codebase Snapshot (what you already have)
------------------------------------------------------------
Packages (pubspec.yaml)
- Core: firebase_core, firebase_auth, cloud_firestore, firebase_storage, firebase_messaging, cloud_functions, firebase_remote_config, firebase_app_check
- UI/State: get, provider, get_storage, flutter_svg, google_fonts
- Media: image_picker, file_picker, video_player, video_compress, light_compressor, image_cropper, camera, flutter_sound, audioplayers, photo_view
- Networking/Utils: dio, http, connectivity_plus, path_provider, share_plus, local_auth, url_launcher
- Notifications: flutter_local_notifications
- Calls: agora_rtc_engine, wakelock_plus
- Others: emoji_picker_flutter, any_link_preview, encrypt

Collections (lib/common/collection_name.dart)
- users, messages, chat (subcollection), groups, groupMessage, broadcast, broadcastMessage, typingStatus
- calls, calling, collectionCallHistory
- config, agoraToken (document under config)

Controllers & Screens (partial highlights)
- Messaging: chat_controller.dart, group_message_controller.dart, broadcast_chat_controller.dart, forward_controller.dart
- Calls: audio_call_controller.dart, video_call_controller.dart; screens/routes for AudioCall, VideoCall, PickUpCall, Call list
- Notifications: firebase_common_controller.dart, notification_controller.dart
- Splash/Login: fetch config/agoraToken doc and store in session

Backend (functions/)
- index.js defines generateTokenV2 (Callable) using agora-token lib (placeholder appId/certificate currently)

Conclusion
- The app already contains the core plumbing for messaging and Agora calls. You mainly need configuration, token issuance, and some signaling/notification hardening.

------------------------------------------------------------
2) Immediate Configuration Checklist
------------------------------------------------------------
Agora (secure token generation)
- Store credentials in Functions runtime config (not Firestore):
  - firebase functions:config:set agora.app_id="YOUR_APP_ID" agora.app_cert="YOUR_APP_CERT"
- Update functions/index.js to read:
  - const appId = functions.config().agora.app_id;
  - const appCertificate = functions.config().agora.app_cert;
- Deploy function:
  - firebase deploy --only functions:generateTokenV2

FCM / Notifications
- Android: google-services.json present (already).
- iOS: Upload APNs key/cert to Firebase console and include GoogleService-Info.plist.
- Verify background handler (_firebaseMessagingBackgroundHandler) and NotificationController initialization.

Native Permissions and Resources
- AndroidManifest:
  - INTERNET, RECORD_AUDIO, CAMERA, WAKE_LOCK
  - Android 12+: BLUETOOTH_CONNECT (optional), FOREGROUND_SERVICE for ongoing call notification
- iOS Info.plist:
  - NSCameraUsageDescription, NSMicrophoneUsageDescription
  - Background modes (audio if needed), Push notifications capability
- Android raw sounds:
  - Place callsound.* and message.* under android/app/src/main/res/raw/

Optional (recommended)
- flutter_callkit_incoming for native incoming call UI (Android CallStyle/ConnectionService, iOS CallKit)

------------------------------------------------------------
3) Messaging Architecture (1:1, Group, Broadcast)
------------------------------------------------------------
Data Model (aligned to current paths)
- One-to-One:
  - messages/{chatId}/chat/{messageId}
    - type: text|image|video|audio|doc|location|status
    - content: text or URL (encrypt content for text if using encrypt)
    - sender, receiver
    - timestamp (serverTimestamp)
    - replyTo: {messageId, previewText?, type?} (optional)
    - reactions: [{uid, emoji}] (optional)
    - deliveredAt, readAt (timestamps, optional)
    - deleted: bool (optional)
- Group:
  - groupMessage/{groupId}/chat/{messageId}
    - Same fields as above + isGroup=true
- Broadcast:
  - broadcastMessage, or write per-recipient into their messages/{chatId}/chat/ (your controllers handle this)
- Typing:
  - typingStatus keyed by chatId+userId with {isTyping, updatedAt}

Realtime
- Chat list stream: maintain per-thread doc with lastMessage, lastMessageAt, participants[] for efficient queries.
- Message stream: orderBy timestamp asc or desc as needed (your UI reverses where necessary).
- Typing: write user’s typing flag and listen per chat.

Sending
- Text: directly create message doc (optionally encrypted with your encrypt helper).
- Media: pick -> compress/thumbnail -> upload to Storage -> write message with mediaUrl/thumbUrl/duration.
- Replies/Reactions: your chat_controller already manages selection and reaction popups; persist minimal fields.

Receipts
- Delivered: set when recipient’s device processes/streams the message (first snapshot).
- Read: mark readAt when chat screen is open/visible (seenMessage() handles iteration and updates).

Notifications
- Current: firebase_common_controller.dart can send direct FCM using stored device tokens.
- Recommended: Cloud Function trigger on message create to send FCM, preventing client-side token enumeration.

Offline/Retry
- Firestore SDK provides offline caching for writes/reads.
- For uploads, implement retry/backoff and indicate “uploading/sending...” status in UI.

------------------------------------------------------------
4) Voice/Video Calling Architecture (Agora)
------------------------------------------------------------
Signaling & History
- Active signaling: use calls/{userId}/calling subcollection (matches current controller logic) or a shared call doc.
- History: calls/{userId}/collectionCallHistory/{timestamp}
  - type: INCOMING|OUTGOING
  - isVideoCall: bool
  - id: counterpart userId (or groupId)
  - timestamp, started, ended
  - dp, callerName, isJoin, isMuted, status (calling|missedCall|ended)
  - isGroup: bool, groupName: string (optional)

Per-call Flow (1:1)
1) Caller presses call:
   - Request Agora token via generateTokenV2 -> returns {token, channelName}
   - Create active call doc (or entry in calling) with channelId, status=ringing
   - Send FCM “Incoming Audio/Video Call…” to callee with callId/channelId
2) Callee receives:
   - Show incoming screen (notification or CallKit-style)
   - Accept -> request own token for same channel (role PUBLISHER), update status=accepted
   - Reject -> status=rejected, cleanup
3) Join:
   - Both sides engine.initialize(appId) then engine.joinChannel(token, channelId, uid or 0)
   - Enable audio/video, manage speaker/camera/mute
   - Keep wakelock_plus enabled during call
4) End:
   - Leave channel, update both users’ collectionCallHistory with ended status/time
   - Remove/cleanup active signaling docs

Group Calls
- Same as above, but calleeIds is an array; all join same channelId, each requests their own token.

Resilience & UX
- Token refresh: handle onTokenPrivilegeWillExpire to fetch a new token if long calls.
- Connectivity: show reconnect UI via connectivity_plus and Agora state callbacks.
- Incoming UI: consider flutter_callkit_incoming for OS-native incoming screens.

------------------------------------------------------------
5) Cloud Functions (Backend)
------------------------------------------------------------
Callable: generateTokenV2 (already scaffolded)
- Read credentials from functions.config().agora.{app_id, app_cert}
- Input (optional): channelName, uid (server can generate channel if not provided)
- Output: { token, channelName }

Trigger: onMessageCreate (recommended)
- Path: messages/{chatId}/chat/{messageId} (and groupMessage counterpart)
- Server-side:
  - Validate participants and get device tokens (excluding sender)
  - Compose data message payload with chatId, messageId, type, preview
  - Send via FCM to all recipients

Trigger: onCallCreate / onCallStatusUpdate (optional)
- Path: calls/{userId}/calling/{callDocId} or shared call doc
- On create with status=ringing:
  - Fetch callee tokens and send FCM “Incoming … Call”
- On status change ended:
  - Write final history records if needed and clean transient state

Note: Keep Agora App Certificate only on server (Functions), never in Firestore or client.

------------------------------------------------------------
6) Firebase Security Rules (Outline)
------------------------------------------------------------
Firestore (pseudocode)
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    function isSignedIn() { return request.auth != null; }
    function isUser(uid) { return request.auth.uid == uid; }

    match /users/{uid} {
      allow read: if isSignedIn();
      allow write: if isUser(uid);
    }

    // One-to-one messages
    match /messages/{chatId} {
      allow read, write: if isSignedIn(); // gate specifics on participants
      match /chat/{messageId} {
        allow read, write: if isSignedIn() && request.auth.uid in resource.data.participants;
      }
    }

    // Groups
    match /groupMessage/{groupId} {
      match /chat/{messageId} {
        allow read, write: if isSignedIn() && request.auth.uid in get(/databases/$(database)/documents/groups/$(groupId)).data.members;
      }
    }

    // Calls history (per user)
    match /calls/{uid} {
      allow read, write: if isUser(uid);
      match /collectionCallHistory/{doc} {
        allow read, write: if isUser(uid);
      }
      match /calling/{doc} {
        allow read, write: if isUser(uid);
      }
    }

    // Config (non-sensitive)
    match /config/{doc} {
      allow read: if isSignedIn(); // ensure doc does not expose secrets
      allow write: if false;
    }
  }
}

Storage (pseudocode)
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    function isSignedIn() { return request.auth != null; }
    match /chatMedia/{chatId}/{messageId}/{file} {
      allow read, write: if isSignedIn() && request.auth.uid in resource.metadata.participants;
    }
  }
}

Adjust to your exact structure—key concept is gating by membership/participants.

------------------------------------------------------------
7) Android & iOS Native Setup
------------------------------------------------------------
Android
- Manifest:
  - INTERNET, RECORD_AUDIO, CAMERA, WAKE_LOCK
  - Android 12+: BLUETOOTH_CONNECT (optional), FOREGROUND_SERVICE
- Foreground service notification for ongoing calls if you want OS persistence
- R8/Proguard:
  - Keep rules for Firebase and Agora (update android/app/proguard-rules.pro when minifyEnabled)
- Resources:
  - android/app/src/main/res/raw/message.* and callsound.*

iOS
- Info.plist:
  - NSCameraUsageDescription, NSMicrophoneUsageDescription
  - UIBackgroundModes (audio) if needed
  - Push notifications capability
- Optional: flutter_callkit_incoming setup (CallKit), PushKit if you implement VoIP pushes

------------------------------------------------------------
8) Phased Milestones
------------------------------------------------------------
Phase 0 — Config
- Set Functions runtime config for Agora; deploy generateTokenV2
- Verify FCM/APNs setup; Android/iOS permissions and resource sounds

Phase 1 — Messaging
- Validate current message write/stream paths for 1:1 and group
- Ensure media uploads to Storage and message doc write with URLs
- Implement delivery/read timestamps (seenMessage() covers read)
- Short-term: client-driven notifications (existing sendNotification)

Phase 2 — Calls (1:1)
- At call start, request token/channel via generateTokenV2
- Populate call!.agoraToken and channelId; join with agora_rtc_engine
- Ensure history writes on join/leave (already in controllers)

Phase 3 — Group Calls & Incoming UX
- Extend signaling to multi-recipient arrays (VideoCallController already handles receiver list)
- Add flutter_callkit_incoming for improved incoming call UX (optional)

Phase 4 — Hardening
- Move message notifications to Cloud Functions triggers
- Tighten Firestore/Storage security rules
- Use Remote Config to toggle features; enforce App Check

------------------------------------------------------------
9) FCM Data Payload Shape (Recommended)
------------------------------------------------------------
New Message
{
  "title": "You have new message(s)",
  "type": "message",
  "chatId": "<chatId>",
  "messageId": "<messageId>",
  "isGroup": "false", // or "true"
  "senderId": "<uid>",
  "preview": "Hi there", // text or type name
  "timestamp": "<ms>"
}

Incoming Call
{
  "title": "Incoming Audio Call...", // or "Incoming Video Call..."
  "type": "call",
  "callId": "<callDocId>",
  "channelId": "<agoraChannel>",
  "callerId": "<uid>",
  "callerName": "<name>",
  "isVideo": "true|false",
  "timestamp": "<ms>"
}

Ensure NotificationController routes to the right screen based on title/type.

------------------------------------------------------------
10) Example Data Models
------------------------------------------------------------
Message (1:1)
{
  "type": "text",
  "content": "EncryptedOrPlain",
  "sender": "<uidA>",
  "receiver": "<uidB>",
  "timestamp": FieldValue.serverTimestamp(),
  "replyTo": { "messageId": "abc123", "type": "text", "previewText": "Hi" },
  "reactions": [{ "uid": "<uidB>", "emoji": "❤️" }],
  "deliveredAt": null,
  "readAt": null
}

Group Message
{
  "type": "image",
  "content": "https://storage/.../image.jpg",
  "sender": "<uidA>",
  "groupId": "<gid>",
  "timestamp": FieldValue.serverTimestamp(),
  "isGroup": true
}

Call History
{
  "type": "INCOMING",
  "isVideoCall": true,
  "id": "<otherUserOrGroupId>",
  "timestamp": 1710000000000,
  "started": 1710000010000,
  "ended": 1710000600000,
  "dp": "<avatarUrl>",
  "callerName": "<name>",
  "isMuted": false,
  "isJoin": true,
  "status": "ended",
  "isGroup": false,
  "groupName": null
}

------------------------------------------------------------
11) Risks & Best Practices
------------------------------------------------------------
- Never ship Agora App Certificate in client/Firestore; keep only in Functions.
- Use short-lived tokens (e.g., 1 hour) and refresh on onTokenPrivilegeWillExpire.
- Consider rate limiting (Functions) and quotas with Firebase App Check enabled (you already include firebase_app_check).
- Validate chat/group membership on server for notifications.
- Minimize Firestore reads with lastMessageAt/lastMessage on thread docs and sensible indexes.
- Encrypt text content if required by product (you already include encrypt).

------------------------------------------------------------
12) How to Export this Document to PDF
------------------------------------------------------------
- Open this Markdown in VSCode: docs/Chatzy-Messaging-Voice-Video-Blueprint.md
- Use the “Markdown: Print” or any Markdown PDF extension to export; or
- File -> Print... -> Save as PDF

------------------------------------------------------------
Appendix: Pointers to Relevant Files
------------------------------------------------------------
- Backend: functions/index.js (generateTokenV2)
- Calls: lib/controllers/app_pages_controllers/audio_call_controller.dart, video_call_controller.dart
- Messaging: lib/controllers/app_pages_controllers/chat_controller.dart, group_message_controller.dart, broadcast_chat_controller.dart
- Notifications: lib/controllers/common_controllers/notification_controller.dart, lib/main.dart (_firebaseMessagingBackgroundHandler)
- Collections map: lib/common/collection_name.dart

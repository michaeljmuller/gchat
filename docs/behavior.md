# Behavior

What GChat does, from the side of the person who uses it, for users,
reviewers and testers. Why it is built this way is in design.md. The
requests behind each feature are in requirements.md.


## Sign-in

- The sign-in screen has a Sign In with Google button. Google's sign-in page
  opens in a system sheet.
- A build with an organization's client ID shows the heading "Sign in to
  Google Chat at" and the organization name, and no field for the client ID.
  The link "Use a different organization…" shows the field. The link "Use"
  and the organization name returns to the built-in client ID.
- A build without a client ID shows a field for it.
- GChat stops the sign-in if the person signing in does not allow every
  permission on Google's consent page.
- GChat stays signed in across launches. Sign Out in Settings signs out.


## Window and sidebar

- One main window. GChat launches with no conversation selected.
- The sidebar has a tab for each kind of conversation that exists: Direct
  (direct messages), Groups (group chats), Spaces and Meetings. GChat
  remembers the selected tab. A dot on a tab means that it has unread
  conversations.
- Meeting chats are the chats that Google Meet makes for calendar events.
  GChat shows them under Meetings, with a video icon.
- In a tab, an unread conversation has a bold title and a dot.
- The date of the most recent activity is in gray at the right of each
  conversation: the time for today, "Yesterday", the weekday in the last
  week, then the date. The full date and time show on hover.
- The search field searches all four kinds of conversation together and shows
  the results under headings.
- Conversations are sorted by most recent activity, or alphabetically
  (configuration).
- A line at the bottom of the sidebar shows connection problems.
- When the relay is out of reach for 30 seconds or more, that line shows "New
  message notification server is down; next check for new messages in N
  seconds." N counts down each second, and shows as minutes and seconds
  from one minute up. While the wait between checks is under 5 seconds, the
  line ends with "polling for new messages every N seconds." instead. Below
  the line, a Check Now button checks at once and starts the waits again
  from 2 seconds. The line goes away when the relay answers again.
- Opening a conversation from Command-K, a shortcut or a notification selects
  its tab.


## Conversation titles

- A direct message has the other person's name.
- A group chat has the first names of the members, in alphabetical order,
  with "Deleted User" last if a member's account was deleted.
- A direct message with a deleted account is titled "Deleted User".
- A direct message with a Chat app has the app's name, or "App" if Google
  gives no name.
- Titles follow name changes on the next launch.
- Google lists some old group chats as direct messages. GChat shows them as
  group chats, under Groups. Such a row can show under Direct with a
  person's name for a moment after the first launch, until GChat asked
  Google about it.


## Transcript

- Messages show the sender's name and avatar, the time, and a separator for
  each day. Consecutive messages from one sender within five minutes share
  one header.
- Text shows Chat markup: bold, italic, strikethrough, code, code blocks,
  links, bullets and mentions. Links are underlined and show the
  pointing-hand cursor.
- Text can be selected. The context menu has Look Up, Copy and Services.
- Images uploaded to Chat appear in the transcript, up to 360 by 270 points.
  A click opens the image in Quick Look. An animated GIF plays, in the
  transcript and above the message field. With Reduce Motion on (System
  Settings > Accessibility > Display), it shows only its first frame.
- Other uploaded files appear as a chip. A click opens the file in Quick
  Look.
- The context menu of an image or a chip has Open and Save As.
- Files from Google Drive appear as a chip that opens in the browser.
- Reactions show below a message: each emoji with its count. The ones that
  the signed-in person added have an accent color. When the pointer rests
  on a reaction, the names of the people who added it show above it.
  The full date and time of a message show when the pointer rests on its
  time. A custom emoji of the
  organization shows as its name, for example :party-dog:, not as an image.
- A click on the person's own reaction removes it. Over it, a red X shows
  in place of the count. A click on a reaction of someone else does
  nothing, so that a reaction is not added by accident.
- Pointing at a message highlights it and shows a control at its top right
  with five common reactions and a button for more. The control acts on the
  highlighted message. The context menu of a message has Add
  Reaction with the same choices. More opens a panel with 48 emoji and a
  field that takes any emoji, typed or from the emoji picker of macOS (All
  Emoji, or Control-Command-Space).
- When GChat is in the background, the control does not show, and a click
  on a reaction only brings GChat to the front.
- A reaction of someone else to a message of the signed-in person makes a
  notification (Notifications and the Dock, below).
- Older messages load when the transcript is scrolled to the top, or with
  Load Earlier Messages.
- When a message arrives and the end of the transcript is in view, the
  transcript scrolls to show the message, with a small space below it.
- When a message arrives and the person scrolled up to read older messages,
  the transcript stays in place. A "New messages" button shows at the
  bottom. A click on it scrolls to the end.
- After the person sends a message, the transcript always scrolls to the
  end.
- Opening a conversation marks it as read here and in Google Chat on other
  devices. A conversation read on another device becomes read here too.


## Sending

- Return sends. Shift-Return or Option-Return adds a line break.
- Paste (Command-V) in the message field takes an image from the clipboard:
  a screenshot, an image copied in another app, or an image file copied in
  the Finder. A picture of it shows above the field, with a button that
  removes it. Return sends the image and the text together as one message,
  or the image alone. A second paste replaces the first image. When the
  clipboard holds text, Paste pastes the text, even if images came with it,
  as from a web page. A GIF stays a GIF, so that it still plays when sent.
- An image that is being sent shows faded in the transcript until Google
  accepts it. If sending fails, Try Again does not upload the image again
  when the upload already worked.
- The smiley button left of the message field opens the emoji picker of
  macOS. Control-Command-Space and Edit > Emoji & Symbols do the same.
- Emoticons change to emoji when a space, a line break or Return follows
  them: :) to 🙂, :( to 🙁, :D to 😀, ;) to 😉, :P to 😛, <3 to ❤️ and
  about 20 more. Short codes change when the closing colon is typed:
  :thumbsup: to 👍, :tada: to 🎉 and about 120 more. The full lists are in
  GChatKit/Sources/GChatKit/Markup/EmojiShortcuts.swift. A setting turns
  this off.
- A message shows in gray until Google accepts it. If sending fails, the
  message shows the reason, Try Again and Delete.


## New conversations

- Command-N opens the New Conversation sheet with a list of people and a
  search field.
- One selected person starts a direct message. Two or more start a group
  chat. Chat starts it and Cancel closes the sheet. A double-click on a
  person starts a direct message.
- If a direct message with that person exists, or a group chat with exactly
  those people, GChat opens it. GChat matches people by user ID. This
  includes a conversation that has no messages yet, after GChat restarts.
  Google does not list such conversations, so GChat remembers the ones it
  started.
- The list is the organization's directory, up to 2000 people.
- Each person shows their email when GChat knows it. When two people in
  the list have the same name and no email is known, each shows their most
  recent conversation instead, or "No conversations". One person can have
  two accounts, and an existing chat has only one of them.
- If the organization does not let apps read its directory, the list has the
  people from existing conversations only. Conversations that never had a
  message do not count: Google lists some of those, with accounts that
  nobody uses. A yellow triangle then shows at
  the top of the sheet. A click on it opens a panel that explains the reason
  and shows Google's error. The close button, or a second click on the
  triangle, closes the panel.


## Message delivery

- In a build with a relay, signed in to the organization of the build, new
  messages arrive within about a second, in every conversation.
- Messages that someone edits or deletes change in an open conversation at
  once. Reactions that someone adds or removes do too.
- Without a relay, or when the relay cannot be reached, GChat polls. It
  checks all conversations together. After a message was sent or received,
  it checks every 2 seconds. Each check that finds nothing makes the wait a
  tenth longer: 30 seconds after about 5 minutes, and at most 10 minutes,
  after about 100 minutes. Refresh (Command-R) checks at once and starts
  the waits again from 2 seconds. Edits and deletions show at the next
  launch. Reactions on the 50 newest messages of the open conversation
  update once a minute while GChat is in front.
- The polling rate is the same whether GChat is in front or not.


## Notifications and the Dock

- GChat posts a notification for each new message from another person in a
  conversation that is not on screen. A click opens that conversation.
- GChat posts a notification when someone else reacts to a message of the
  signed-in person, in a conversation that is not on screen. It shows who,
  the emoji and the message text. This needs push delivery: while GChat
  polls, reactions make no notifications.
- The Dock icon shows the number of unread conversations.
- Closing the window leaves GChat running, so notifications continue. A
  click on the Dock icon shows the window again.


## Keyboard shortcuts

    Command-N          New Conversation
    Command-K          jump to a conversation by name
    Command-1 to 9     the nine most recently active conversations
    Command-R          refresh the conversation list and the open
                       conversation
    Command-comma      Settings
    Return             send
    Shift-Return       line break


## Settings window

General:

- Quit GChat when the window is closed. Off by default.
- Check for updates automatically. On by default. Only in a build that has
  an updater (next section).
- Download and install updates automatically. Off by default. Locked when
  the setting above is off.

Messages:

- Change emoticons and short codes to emoji. On by default.

Sidebar:

- Sort conversations: most recent first (default) or alphabetically.
- Show date of last activity. On by default.
- Hide direct messages with deleted users. On by default.
- Hide direct messages with apps. Off by default. When on, the next setting
  is on and locked.
- Hide direct messages with unnamed apps. On by default.

The settings for hidden conversations also apply to Command-K and to
Command-1 to Command-9.

Notifications:

- Notify me about new messages. On by default.
- Notify me about reactions to my messages. On by default.
- Show message text in notifications. On by default.
- If macOS has notifications turned off for GChat, a warning shows with a
  button that opens System Settings.

Account:

- The signed-in name and email address, the OAuth client ID, and Sign Out.


## Updates

A release for an organization has an updater. A development build has none,
and neither has a build without an address for updates. Without an updater,
Check for Updates is disabled and the two settings do not show.

GChat > Release Notes opens a window with the notes of the version that
runs and of all earlier releases, newest first. The notes are inside the
app, so the window needs no network. The item is disabled in a build that
has no notes, such as a development build.

- GChat looks for a new version once a day.
- When a newer version exists, a window shows its version and the release
  notes. The notes cover every release that is newer than the copy that
  runs, newest first. The buttons are Install Update, Remind Me Later and
  Skip This Version.
- Install Update downloads the new version, makes sure that it is genuine,
  replaces the app and starts it again. The sign-in and the settings stay.
- With "Download and install updates automatically" on, GChat downloads a
  new version without a question, and installs it when GChat quits.
- GChat > Check for Updates looks at once. If there is no newer version, a
  window says so.

The version in these windows is the number of commits, for example 143. The
About window shows the same number after the commit ID.


## Problem reports

Help > Report a Problem opens a window with a report for the developer.
GChat sends the report nowhere. The person who makes it reads it and passes
it on.

- The top of the window says what the report contains and what it does not
  contain.
- A field takes a description of what happened.
- Below it is the whole report: the description, the versions of GChat and
  macOS, the kind of processor, the time when GChat started, and the log
  lines of GChat since then.
- Copy puts the report on the clipboard. Share opens the share sheet of
  macOS with the report as a text file. Save writes the report to a file
  and shows it in Finder.

The log covers only the time since GChat was last started. A report is
most useful directly after the problem, before GChat quits.


## About window

GChat > About GChat shows:

- The version line. For a release, for example "Version 8651591 (commit 112
  at Oct 7, 2026 12:04 PM)". 8651591 is the ID of the commit that the
  release was built from. 112 is the number of commits up to it. The time
  is the time of that commit.
- For a development build, "Version development (built Oct 7, 2026 12:10
  PM)", with the time of the build.
- The line "A vibe-coded native Mac application for Google Chat."
- A link to the source code.

Times are in the time zone of the Mac. A release that was built from changes
that were not committed shows "-modified" after the commit ID.


## Messages sent from GChat

Google Chat shows a label next to the sender's name on messages that GChat
sends. The label has the app name from the organization's Cloud project.
Google adds it to every message sent through the API.

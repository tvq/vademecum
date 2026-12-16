area :setup, "how an installation becomes the chat of one organization and who decides on its settings"

setting :outgoing_mail, "outgoing mail; turned on when the operator gives a mail server, a sender address and the " \
                        "public address of the installation", by: :operator, default: false
rule :no_mail_without_outgoing_mail, "without outgoing mail the system sends no emails", about: :outgoing_mail

setting :attachment_size_cap, "the largest file that can be attached to a message",
        by: :operator, default: "no limit"

setting :rooms_by_admins_only, "only administrators create open and closed rooms",
        by: :administrator, default: false
setting :emoji_by_admins_only, "only administrators add custom emoji", by: :administrator, default: false
setting :voice_notes,          "voice notes can be recorded in the message box", by: :administrator, default: true
setting :verify_email_on_join, "a new person must first verify their email address",
        by: :administrator, default: false

define :account, "the organization that uses this installation" do
  one  :name,     "name"
  one  :logo,     "logo", optional: true
  one  :styles,   "custom styles", optional: true
  one  :join_code
  many :settings, "settings"
end
rule :one_account, "an installation has exactly one account", about: :account

define :join_code, "the secret in the join link"

action :set_up, "to start the installation for the first time", creates: :account,
       by: :guest, if: "the installation has no account yet" do
  effect "the account is created, and the person who creates it becomes the first administrator"
  effect "an open room “All Talk” is created", creates: :room
  effect "the administrator is signed in and sees that room"
end

action :share_join_link, "to share the join link", reads: :account, by: :member

action :edit_account, "to change the account's name or logo", changes: :account, by: :administrator do
  effect "the change applies to everyone at once"
end

action :edit_styles, "to change the custom appearance styles", changes: :account, by: :administrator do
  effect "custom styles change how the chat looks for everyone"
end

action :change_settings, "to change the account's settings", changes: :account, by: :administrator do
  effect "the change applies to everyone at once"
end

action :reset_join_code, "to generate a new join code", changes: :account, by: :administrator do
  effect "the new code invalidates the existing join link"
end

define :import, "a one-time load of history from another chat: rooms, people and messages" do
  states :pending, :processing, :completed, :failed
end

action :start_import, "to start an import from an export file", creates: :import, by: :administrator do
  effect "accepts only a Slack or Discord export archive"
  effect "recognizes by itself whether it is a Slack or a Discord export"
  effect "loads rooms, people and messages from the archive, room by room"
end

action :follow_import, "to follow the progress of an import", reads: :import, by: :administrator do
  effect "you can see how many rooms have already been loaded"
  effect "a failed import gives the reason", if: :failed
end

action :retry_import, "to retry an import that failed or stalled", changes: :import,
       to: :pending, by: :administrator

event :import_begins,   "no other import is running", changes: :import, from: :pending, to: :processing
event :import_finishes, "loading has finished",       changes: :import, from: :processing, to: :completed
event :import_fails,    "the file cannot be read, is too large, or the import crashed", changes: :import,
                        to: :failed
limit :import_stall, "an import without progress is considered stalled after", 10, :minutes, about: :import

scenario :first_run, :guest, "to set up the organization's chat on a fresh installation" do
  step :operator, "starts the installation on a server"
  step :guest,    :set_up, "on a fresh installation, enters a name, email, password and optionally an avatar"
end

scenario :invite_people, :member, "to bring more people into the chat, so that they start talking with the team" do
  step :member, :share_join_link, "copies the join link or shows its QR code"
  step :member, "passes the link on outside the system, through any channel"
  step :guest,  :join, "opens the link and enters a name, email, password and optionally an avatar"
end

# What we do not know yet
question "By default there is no limit on attachment size. Is that a deliberate choice for a server of your own?",
         about: :attachment_size_cap

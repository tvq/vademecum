area :identity, "who is who, how they get into the chat, how they regain access and how an administrator takes it away"

action :join, "to join the chat from a join link", creates: :user,
       by: :guest, if: [:member, "knows the current join code"] do
  effect "an account is created, and the new person is signed in at once"
  effect "it starts with verifying the address through a link from an email; the rest of the details are given " \
         "after opening the link",
         if: [:verify_email_on_join, :outgoing_mail], via: :mail_server,
         because: "without mail nobody would finish creating an account"
  effect "instead of a new account, leads to signing in", if: "this email already has an account"
end

action :request_password_reset, "to ask for a password reset link", on: :user,
       by: :guest, if: [:member, :outgoing_mail] do
  effect "sends a link for setting a new password", via: :mail_server
end
action :reset_password, "to set a new password from the link in an email", changes: :user,
       by: :guest, if: [:member, :outgoing_mail, "has a valid link from the email"]

action :view_profile, "to view a user's profile",                  reads:   :user, by: :member
action :edit_profile, "to change the name, description or avatar", changes: :user, by: :member, if: :own

action :change_credentials, "to change the email or password", changes: :user, by: :member, if: :own do
  never  unless: "the current password was given",
         because: "the password reset link goes to the email address, so changing the address alone would let " \
                  "someone take over the account for good"
  effect "after a password change, a new session starts on this device"
  effect "the refusal says what is missing", if: "the current password is wrong or was not given"
end

action :get_sign_in_link, "to get a user's sign-in link", on: :user do
  allow :member, if: :own
  allow :administrator
end

action :change_role, "to make a member an administrator or the other way round", changes: :user,
       by: :administrator, if: :member

action :deactivate, "to deactivate a user's account", changes: :user, from: :active, to: :deactivated,
       by: :administrator do
  effect "their sessions and open connections end"
  effect "they lose open and closed rooms; direct conversations stay", deletes: :membership
  effect "they lose push subscriptions and search history"
end

action :ban, "to ban a user", changes: :user, from: :active, to: :banned, by: :administrator do
  effect "their sessions and open connections end"
  effect "the public IP addresses they connected from are blocked"
  effect "all their messages are deleted; they disappear for everyone live", deletes: :message
end

action :unban, "to remove the ban", changes: :user, from: :banned, to: :active, by: :administrator do
  effect "the address blocks disappear"
  effect "deleted messages do not come back"
end

action :add_bot,       "to add a bot",                                  creates: :user, by: :administrator, if: :bot
action :edit_bot,      "to change a bot's name, avatar or webhook URL", changes: :user, by: :administrator, if: :bot
action :reset_bot_key, "to issue a bot a new key",                      changes: :user, by: :administrator, if: :bot

rule :new_password_ends_sessions, "a password change ends all of the user's sessions and their push subscriptions",
     about: :user, because: "with a new password the account owner cuts off anyone who got into it"
rule :blocked_address_cannot_write, "no request that changes anything gets through from a blocked IP address",
     about: :user

limit :credential_change_attempts, "attempts to enter the current password in the profile", 10, :attempts,
      per: [3, :minutes], about: :user
limit :reset_requests, "requests for a new password for one address", 3, :requests, per: [15, :minutes], about: :user
limit :reset_link_lifetime, "validity of the password reset link", 15, :minutes, about: :user
limit :email_verification_lifetime, "validity of the email verification link", 1, :days, about: :user

define :session, "a user's sign-in on one device; it lasts until they sign out or something ends it", of: :user

action :sign_in, "to sign in with email and password", creates: :session, by: :guest, if: { user: :active } do
  effect "shows the last visited room"
  effect "the refusal reads the same for wrong details, an inactive account and too many attempts"
end

action :sign_in_with_link, "to get in with a sign-in link, without a password", creates: :session,
       by: :guest, if: [{ user: :active }, "has a valid sign-in link"] do
  effect "getting in must be confirmed"
  effect "the password does not change, and the device is signed in"
end

action :sign_out, "to sign out on this device", deletes: :session, by: :member
limit :sign_in_attempts, "sign-in attempts", 10, :attempts, per: [3, :minutes], about: :session
rule :help_contact, "the sign-in page shows the email address of the first administrator", about: :session,
     because: "people should know whom to ask for help with their account"

define :sign_in_link, "a URL that signs whoever opens it in as a given user without asking for a password; " \
                      "also shown as a QR code"
limit :sign_in_link_lifetime, "validity of the sign-in link", 4, :hours, about: :sign_in_link
rule :new_password_voids_links, "a password change invalidates sign-in links issued earlier", about: :sign_in_link,
     because: "a new password should cut off anyone who had access, including through a link issued in the past"

scenario :sign_in_with_password, :guest, "to get into the chat" do
  step :guest, :sign_in, "enters email and password"
end

scenario :back_in_by_mail, :guest, "to get back into the chat after forgetting the password, without anyone's help" do
  step :guest, :request_password_reset, "enters their email on the sign-in page"
  step :guest, :reset_password, "opens the link from the email and enters a new password"
end

scenario :back_in_with_admin, :administrator, "to help a person who has lost access, even without outgoing mail" do
  step :administrator, :get_sign_in_link, "opens that person's profile and copies their sign-in link"
  step :administrator, "passes the link on outside the system, through any channel"
  step :guest, :sign_in_with_link, "still does not know the password"
end

scenario :back_in_by_operator, :guest, "to get a new password when there is no outgoing mail" do
  step :operator, "sets a new password with an administrative command on the server and passes it to the person"
end

scenario :close_account, :administrator, "to close the account of someone who has left the team, or to remove a bot" do
  step :administrator, :deactivate
end

scenario :undo_mistaken_ban, :administrator, "to bring back someone whose ban turned out to be a mistake" do
  step :administrator, :unban
end

# What we do not know yet
question "How does deactivation differ from a ban in business terms, and why does deactivation keep direct " \
         "conversations?", about: :user
question "A role change is meant to apply only to people. The code does not exclude a bot from it. Is that an " \
         "oversight?", about: :user
question "Can an administrator ban or deactivate another administrator, including the last one?", about: :user
question "Whoever got in with a sign-in link still does not know the password, and will not change it in the " \
         "profile, because the change requires the current one. Without mail, only the operator will set them a " \
         "new password. Is that how it should be?", about: :sign_in_link

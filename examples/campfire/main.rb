product :campfire, "a self-hosted team chat; one installation serves one organization: " \
                   "people talk in rooms, and bots plug other systems into the conversation"
# This file describes the product roughly: what it is, who uses it and what is outside it. Areas have their own files.
# Derived from the code of github.com/basecamp/once-campfire (revision 8a58768 of 2026-12-10), without an interview
# with the owner, so it is unofficial and unconfirmed. The words are explained in ../../docs/words.md. Reading order:
# main, setup, identity, rooms, conversation, notifications, search, bots, scenarios, questions.

actor :operator, "a person who runs and maintains the installation on a server: sets the configuration and issues " \
                 "administrative commands; acts outside the application and need not have an account in it"
actor :guest,    "a person who is not signed in"
actor :user,     "an account of a person or a bot in this installation" do
  one    :name,          "name"
  one    :description,   "description", optional: true
  one    :avatar,        "avatar", optional: true
  role   :member,        "a signed-in person with an active account; talks in the rooms they belong to; signs in " \
                         "with email and password"
  role   :administrator, "a member who also manages the account, people and bots", is: :member
  role   :bot,           "a program that takes part in the conversation like a user: has a name and an avatar, " \
                         "belongs to rooms and posts through the API; instead of a password it has a key, and " \
                         "optionally a webhook URL"
  states :active, :deactivated, :banned
end

external :mail_server,  "a service through which the system sends emails; optional"
external :push_service, "a service of the browser or the system that delivers notifications to the user's device"
external :web_page,     "any page on the internet that someone pasted a link to in a message"

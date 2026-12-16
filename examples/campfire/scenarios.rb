# Journeys and scenarios across several areas. A file without area speaks about the whole product. These are proposals
# derived from the code, which only the owner can confirm.

journey :from_install_to_first_chat, :administrator,
        "to launch a chat for the organization, so that the team talks in one place",
        through: [:first_run, :invite_people, :post_message]

journey :an_ordinary_day, :member,
        "an ordinary day: nobody misses what concerns them, and everyone finds what they are looking for",
        through: [:sign_in_with_password, :read_conversation, :get_notified, :boost_message,
                  :start_direct_conversation, :find_message]

scenario :phone_next_to_laptop, :member, "to be signed in on the phone too, without typing the password, and to get " \
                                     "only wanted notifications" do
  step :member, :get_sign_in_link,  "opens their profile and shows the QR code of the sign-in link"
  step :guest,  :sign_in_with_link, "scans the code with the phone and confirms"
  step :member, :subscribe,         "on the phone"
  step :member, :set_involvement,   "in the rooms that should stay quiet"
end

scenario :move_from_another_chat, :administrator, "to move the team from another chat without losing history" do
  step :guest,         :set_up
  step :administrator, :start_import, "uploads the export archive"
  step :administrator, :follow_import
  step :member,        :share_join_link
  step :guest,         :join
end

scenario :bot_joins_the_team, :administrator,
     "to plug another system into the conversation, so that people see its information without leaving the chat" do
  step :administrator, :add_bot, "enters the bot's name, optionally an avatar and a webhook URL"
  step :bot,           :post,    "another system reports events in the room"
  step :member,        :post,    "people ask the bot in the conversation"
end

scenario :remove_someone_harmful, :administrator,
     "to cut off at once someone who does harm, and to remove what they wrote" do
  step :administrator, :ban,             "from that person's profile"
  step :administrator, :reset_join_code, "so that the old join link does not let them in again"
end

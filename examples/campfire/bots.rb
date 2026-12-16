area :bots, "how other systems take part in the conversation: a bot posts through the API, and the system calls it " \
            "when someone addresses it"

define :bot_key, "a secret with which a bot proves who it is on every API call"
rule :bots_use_only_the_api, "a bot acts only through the bot API: on messages and boosts in its rooms",
     about: :bot

effect :add_bot,       "you can see the bot key and the API URLs"
effect :edit_bot,      "an empty URL turns the webhook off"
effect :reset_bot_key, "the new key invalidates the previous one"

effect :post, "the system sends the content, the author and the room to the webhook of the bot the message mentions"
effect :post, "in a direct conversation with a bot, the system calls its webhook on every message"
effect :post, "a message from the bot itself does not call the webhook"
effect :post, "from there on, a bot's message works like a human's message"
effect :read_messages, "a bot fetches a room's messages page by page"

define :webhook, "a URL on the bot's side to which the system sends messages addressed to that bot"
rule :webhook_may_be_internal, "a webhook URL may point to a service on an internal network", about: :webhook,
     because: "only an administrator sets it, and operators point bots at their own internal services"
limit :webhook_reply_time, "time for the webhook to reply", 7, :seconds, about: :webhook

event :webhook_answers, "the webhook replied with text or a file", creates: :message do
  effect "the reply becomes a message from the bot in the same room"
end

event :webhook_fails, "the webhook did not reply in time or its URL is unreachable", creates: :message do
  effect "the bot posts in the room that the reply failed"
end

event :webhook_stays_silent, "the webhook replied with an empty response", on: :webhook do
  effect "posts nothing; the bot can post later through the API"
end

scenario :ask_bot, :member, "to get an answer from another system in the conversation" do
  step :member, :post, "mentions the bot or writes to it in a direct conversation"
  step :bot, "replies to the webhook with text or a file"
end

scenario :bot_reports, :bot, "to tell people in a room about something from another system" do
  step :bot, :post, "sends text or a file to the room's URL, giving its key"
end

# What we do not know yet
question "A bot belongs to all open rooms, so it can read every one of them. Is that intended?", about: :bot

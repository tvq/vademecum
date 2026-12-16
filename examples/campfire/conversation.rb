area :conversation, "what happens in a room: messages, files, reactions and what may be done with them"

define :message, "something said in a room: formatted text, a file or a sound", in: :room

action :read_messages, "to read a room's messages", reads: :message, by: [:member, :bot]

action :post, "to send a message", creates: :message, by: [:member, :bot] do
  never  if: "the attached file is larger than the set limit", about: :attachment_size_cap
  never  if: "it is a voice note", unless: :voice_notes
  effect "appears at once for everyone who has the room open"
  effect "the refusal gives the largest allowed size", if: "the attached file is larger than the set limit"
  effect "an image gets a thumbnail, and a video gets a preview frame and a version for playing"
  effect "a file that cannot be read as an image or a video is posted without a preview",
         because: "a file that could not be decoded is still a message"
  effect "the content “/play name” shows as a sound to play, if such a sound exists"
  effect "a pasted link gets a preview from the data the page gives about itself", via: :web_page
  effect "only the link remains", if: "the page does not answer in time or gives no data"
end

action :edit_message, "to change a message's content", changes: :message do
  allow  :member, :bot, if: :creator
  allow  :administrator
  effect "the change appears at once for everyone who has the room open"
end

action :delete_message, "to delete a message", deletes: :message do
  allow  :member, :bot, if: :creator
  allow  :administrator
  effect "disappears at once for everyone who has the room open"
end
rule :typing_is_visible, "people in a room see who is typing right now", about: :room

define :mention, "a pointer to a specific user in a message's content (@name); only a mention of someone who " \
                 "belongs to the room counts"
define :attachment, "a file attached to a message"
define :sound, "a built-in sound effect"

define :boost, "a short reaction added to a message: a few characters or an emoji", in: :message

action :add_boost, "to add a boost to a message", creates: :boost, by: [:member, :bot] do
  effect "appears at once for everyone who has the room open"
end
action :remove_boost, "to remove a boost", deletes: :boost, by: [:member, :bot], if: :creator
limit :boost_length, "boost length", 16, :characters, about: :boost

define :custom_emoji, "an image added by the team, put into messages and boosts with the shortcut :name:"

action :add_emoji, "to add a custom emoji", creates: :custom_emoji do
  allow :member, unless: :emoji_by_admins_only
  allow :administrator
end

action :remove_emoji, "to remove a custom emoji", deletes: :custom_emoji do
  allow :member, if: :creator
  allow :administrator
end
limit :emoji_name_length, "custom emoji name length", 14, :characters, about: :custom_emoji
limit :emoji_image_size, "custom emoji image size", 128, :kilobytes, about: :custom_emoji

scenario :read_conversation, :member, "to read the conversation in a room" do
  step :member, :enter
  step :member, :read_messages, "scrolls up for older messages"
end

scenario :post_message, :member, "to say something to the people in a room" do
  step :member, :post
end

scenario :boost_message, :member, "to add a short reaction to a message" do
  step :member, :add_boost
end

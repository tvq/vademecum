area :rooms, "who talks with whom: kinds of rooms, who belongs to them and who manages them"

place :room, "a place for conversation; every message belongs to exactly one room" do
  accessed_by :member, :bot, through: :membership
  kinds open:   "all active users belong to it, including bots and those who join later",
        closed: "only the people chosen by whoever manages the room belong to it",
        direct: "a private conversation; for a given set of people exactly one such room exists"
end
rule :outsiders_see_no_room, "whoever does not belong to a room is told that the room does not exist or is unavailable",
     about: :room

define :membership, "a user's membership in a room", in: :room, of: :user do
  states :involvement, "how much the user wants to be told about a given room; each person sets it themselves, " \
                       "separately for each room",
         mentions:   "a notification only when someone mentions them",
         everything: "a notification about every message",
         nothing:    "no notifications",
         invisible:  "no notifications, and the room disappears from the list of rooms"
  starts_as :everything, if: { room: :direct }
  flag :unread,  "a mark on the room: it has messages the user has not seen yet"
  flag :present, "the user is present in the room when they have it open on any device"
end

action :enter, "to enter a room", reads: :room, by: :member do
  effect "shows the latest messages"
  effect "shows the conversation around that message", if: "they come in from a link to a specific message"
end

action :create_room, "to create a room", creates: :room do
  allow  :member, if: :direct
  allow  :member, unless: :rooms_by_admins_only
  allow  :administrator
  effect "the room appears on the list for everyone who belongs to it"
  effect "instead of a second room for the same set of people, the existing one opens", if: :direct
end

action :edit_room, "to change a room's name, members or kind", changes: :room do
  allow  :member, if: :creator
  allow  :administrator
  never  if: :direct,
         because: "the participants agreed to a private conversation, not to one whose circle someone will later widen"
  effect "an open room can become closed and the other way round"
  effect "refreshes the list of rooms for the members"
  effect "whoever lost membership loses access to the room at once"
end

action :delete_room, "to delete a room", deletes: :room do
  allow  :member, if: :creator
  allow  :member, if: :direct
  allow  :administrator
  effect "all members lose access at once, and the room disappears from their lists", deletes: :membership
  effect "the room's messages are deleted later, in the background", deletes: :message
end

action :set_involvement, "to set your own involvement in a given room", changes: :membership,
       by: :member, if: :own do
  effect "only these levels can be chosen", only: [:everything, :nothing], if: { room: :direct }
  effect "a level outside this list is not rejected", if: { room: :direct }
end

scenario :create_open_room, :member, "to give the whole team a place for a shared topic" do
  step :member, :create_room, "enters the room's name", if: :open
end

scenario :create_closed_room, :member, "to talk in a chosen group" do
  step :member, :create_room, "enters the room's name and chooses people", if: :closed
end

scenario :start_direct_conversation, :member, "to talk privately with one or more people" do
  step :member, :create_room, "chooses one or more people", if: :direct
end

scenario :talk_from_profile, :member, "to talk privately with the person whose profile I am viewing" do
  step :member, :view_profile
  step :member, :create_room, "starts the conversation from the profile", if: :direct
end

# What we do not know yet
question "An administrator cannot change or delete a room they do not belong to. Is that intended?", about: :room
question "Does the creator of a closed room belong to it themselves?", about: :room
question "Can you start a direct conversation without choosing anyone but yourself?", about: :room
question "Must open and closed rooms have a name? Does a direct room have a name?", about: :room
question "What does a list of members given for an open room mean: is it ignored or rejected?", about: :room
question "Can an open or closed room be turned into a direct one?", about: :room
question "Who stays in the room when an open room becomes closed?", about: :room
question "Can a bot be chosen for a closed room or for a direct conversation?", about: :room
question "Can a change of members remove the person who makes it, or empty the room?", about: :room
question "Can a deleted direct conversation be started again?", about: :room
question "Does the setting “only administrators create rooms” also block turning a closed room into an open one?",
         about: :rooms_by_admins_only
question "Should the system reject levels other than “everything” and “nothing” in a direct room?", about: :membership
question "Does a member keep their involvement level when the room is changed?", about: :membership
question "What is the “invisible” level for: to hide a room that cannot be left?", about: :involvement

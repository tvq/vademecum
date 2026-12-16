area :notifications, "how a user knows that something has happened when they are not looking at the room"

limit :presence_expiry, "presence expires without a refresh after", 60, :seconds, about: :present

define :push_subscription, "the consent of one browser or device to receive notifications " \
                           "for a given user", of: :user

action :subscribe, "to turn on notifications on a device", creates: :push_subscription, by: :member, if: :own

action :unsubscribe, "to turn off notifications on a device", deletes: :push_subscription, by: :member, if: :own do
  effect "the other devices still get notifications"
end

action :test_push, "to send a test notification", on: :push_subscription, by: :member, if: :own do
  effect "sends a test notification to the chosen device", via: :push_service
end
limit :push_excerpt_length, "the start of the message in a notification", 200, :characters, about: :push_subscription

effect :post, "marks the room as unread for members who are not present, except the author and those who have it " \
              "invisible", changes: :membership, sets: :unread
effect :post, "a member with involvement “everything” gets a push", via: :push_service
effect :post, "a member with involvement “mentions” gets a push when the message mentions them", via: :push_service
effect :post, "no push goes to the author or to anyone who is present in the room"
effect :post, "only an active user gets a push"
effect :post, "the notification shows the author and the start of the message"
effect :post, "the notification also shows the room's name", unless: "it is a direct conversation"

effect :enter, "clears the unread mark", changes: :membership, clears: :unread

effect :ban, "push subscriptions stay, but nothing arrives on them",
       because: "removing the ban should bring notifications back, and someone who cannot sign in should not " \
                "get the content of conversations"

effect :sign_out, "this device's push subscription disappears", deletes: :push_subscription

scenario :turn_on_notifications, :member, "to know about messages even when the chat is not open" do
  step :member, :subscribe, "allows notifications in the browser"
end

scenario :get_notified, :member, "to tell those who want to know but are not looking" do
  step :member, :post
  step :member, :enter, "another member opens the notification and lands in the room"
end

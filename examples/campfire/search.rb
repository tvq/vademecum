area :search, "how to find something someone once wrote"

define :query, "the words a user searches messages with; the system remembers their recent searches"

action :search_messages, "to search messages", creates: :query, by: :member do
  effect "results come only from rooms the searcher belongs to"
  effect "only messages that contain all the words of the query match"
  effect "search operators do not work"
end

action :clear_recent_queries, "to clear your own list of recent searches", deletes: :query, by: :member
limit :recent_queries, "recent searches remembered", 10, :queries, about: :query

scenario :find_message, :member, "to get back to something that was said in a conversation" do
  step :member, :search_messages, "types the words"
  step :member, :enter, "goes from a result to the conversation around that message"
end

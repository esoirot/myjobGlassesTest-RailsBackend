module QueryCounter
  # Returns the number of SQL queries fired inside the given block,
  # excluding schema introspection (SCHEMA) and cached queries (CACHE).
  def count_queries(&block)
    count = 0
    counter = ->(_name, _start, _finish, _id, payload) {
      count += 1 unless payload[:name].in?(%w[SCHEMA CACHE])
    }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end
end

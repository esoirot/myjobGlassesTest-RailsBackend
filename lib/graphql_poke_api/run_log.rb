module GraphqlPokeApi
  class RunLog
    attr_reader :total_declared, :succeeded, :failed_names

    def initialize(total_declared:, succeeded:, failed_names:)
      @total_declared = total_declared
      @succeeded = succeeded
      @failed_names = failed_names
    end

    def print_summary(logger: $stdout)
      logger.puts "[PokeAPI] === Seed Summary ==="
      logger.puts "[PokeAPI]   Total declared by API : #{total_declared}"
      logger.puts "[PokeAPI]   Successfully fetched  : #{succeeded}"
      logger.puts "[PokeAPI]   Failed                : #{failed_names.size}"
      logger.puts "[PokeAPI]   Failed names          : #{failed_names}" if failed_names.any?
    end
  end
end

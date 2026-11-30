# frozen_string_literal: true

module Ferrum
  class Downloads
    #
    # Tracking and awaiting downloads, shared by {Downloads} and
    # {Page::Downloads}. {Contexts} hands every download to the views it
    # belongs to through {#track} and {#finish}.
    #
    module Collection
      WAIT_TIMEOUT = 5

      #
      # Every download started, finished or not.
      #
      # @return [Array<Download>]
      #
      def files
        @files.values
      end

      #
      # Runs the block and waits for the download it starts to finish.
      #
      # @param [Numeric, Deadline] timeout
      #   How long the block and the download may take together, in seconds.
      #
      # @yield The code that starts the download, e.g. clicking a link.
      #
      # @return [Download, nil]
      #   The finished download, {Download#completed?} or {Download#canceled?}.
      #   `nil` if it doesn't finish in time.
      #
      # @raise [ArgumentError]
      #   If no block is given.
      #
      # @example
      #   page.await_download { page.at_css("#download").click }.path # => "/tmp/downloads/file.pdf"
      #
      def await_download(timeout: WAIT_TIMEOUT)
        raise ArgumentError, "await_download needs a block that starts the download" unless block_given?

        deadline = Deadline.wrap(timeout)
        waiter = { guid: nil, cell: Concurrency::Cell.new }
        @waiters_mutex.synchronize { @waiters << waiter }
        yield
        waiter[:cell].value if waiter[:cell].wait(deadline)
      ensure
        @waiters_mutex.synchronize { @waiters.delete(waiter) }
      end

      #
      # Same as {#await_download}, but raises if the download doesn't finish in time.
      #
      # @param [Numeric, Deadline] timeout
      #
      # @yield The code that starts the download.
      #
      # @return [Download]
      #
      # @raise [TimeoutError]
      #   If the download doesn't finish in time.
      #
      # @raise [ArgumentError]
      #   If no block is given.
      #
      def await_download!(timeout: WAIT_TIMEOUT, &)
        await_download(timeout: timeout, &) || raise(TimeoutError)
      end

      #
      # Starts tracking a download that has just begun.
      #
      # @param [Download] download
      #
      # @return [void]
      #
      # @api private
      #
      def track(download)
        @files[download.guid] = download
        @waiters_mutex.synchronize { @waiters.find { |w| w[:guid].nil? }&.store(:guid, download.guid) }
      end

      #
      # Hands a completed or canceled download to the waiters of {#await_download}.
      #
      # @param [Download] download
      #
      # @return [void]
      #
      # @api private
      #
      def finish(download)
        waiters = @waiters_mutex.synchronize { @waiters.select { |w| w[:guid] == download.guid } }
        waiters.each { |w| w[:cell].set(download) }
      end

      private

      def init_collection
        @files = Concurrent::Map.new
        @waiters = []
        @waiters_mutex = Mutex.new
      end
    end
  end
end

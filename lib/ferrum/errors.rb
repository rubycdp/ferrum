# frozen_string_literal: true

module Ferrum
  # Base class for all errors raised by Ferrum.
  class Error               < StandardError; end
  # Raised when the referenced browser target cannot be found.
  class NoSuchTargetError   < Error; end
  # Raised when Chrome reports that the referenced page no longer exists, a {NoSuchTargetError} for pages.
  class NoSuchPageError     < NoSuchTargetError; end
  # Raised when no browser binary can be found at the configured path.
  class BinaryNotFoundError < Error; end

  # Raised when a required file path option is empty.
  class EmptyPathError < Error
    def initialize(message = "PATH is empty, there's nowhere to look for the executable")
      super
    end
  end

  # Raised when a request fails to reach the server, e.g. due to DNS or
  # connectivity issues.
  class StatusError < Error
    def initialize(url, message = nil)
      super(message || "Request to #{url} failed to reach server, check DNS and server status")
    end
  end

  # Raised when waiting for a response from the browser times out.
  class TimeoutError < Error
    # The CDP method that didn't answer in time, `nil` when the wait wasn't for a command.
    #
    # @return [String, nil]
    attr_reader :command

    # The session the command was sent to, `nil` for the browser-wide session.
    #
    # @return [String, nil]
    attr_reader :session_id

    #
    # @param [String, nil] command
    #   The CDP method that timed out.
    #
    # @param [String, nil] session_id
    #   The session it was sent to.
    #
    def initialize(command = nil, session_id: nil)
      @command = command
      @session_id = session_id
      super()
    end

    #
    # Explains that waiting for a response timed out, naming the command when
    # there was one.
    #
    # @return [String]
    #
    def message
      "Timed out waiting for #{awaited}, set the :timeout option higher if it's expected to be slow"
    end

    private

    def awaited
      return "response" unless @command

      @session_id ? "a response to #{@command} (session #{@session_id})" : "a response to #{@command}"
    end
  end

  # Raised when an evaluated script takes too long to return a value.
  class ScriptTimeoutError < TimeoutError
    #
    # Explains that the evaluated script timed out.
    #
    # @return [String]
    #
    def message
      "Timed out waiting for evaluated script to return a value"
    end
  end

  # Raised when connecting to a running browser at `:url` or `:ws_url` takes
  # longer than `:process_timeout`.
  class ConnectTimeoutError < TimeoutError
    # The host and port connected to.
    #
    # @return [String]
    attr_reader :address

    # The seconds the connection was given.
    #
    # @return [Numeric]
    attr_reader :timeout

    #
    # @param [String] address
    #   The host and port connected to.
    #
    # @param [Numeric] timeout
    #   The seconds the connection was given.
    #
    def initialize(address, timeout)
      @address = address
      @timeout = timeout
      super()
    end

    #
    # Explains that the browser couldn't be reached in time.
    #
    # @return [String]
    #
    def message
      "Couldn't connect to the browser at #{address} within #{timeout} seconds. Check it's reachable, or set " \
        "the :process_timeout option to a higher value if it's slow to answer."
    end
  end

  # Raised by `go_to!`, `refresh!`, `back!` and `forward!` when the page
  # doesn't load in time.
  class NavigationTimeoutError < TimeoutError
    # The URL navigated to.
    #
    # @return [String]
    attr_reader :url

    # URLs of the requests still pending when the timeout was reached.
    #
    # @return [Array<String>]
    attr_reader :pendings

    #
    # @param [String] url
    #   The URL navigated to.
    #
    # @param [Array<String>] pendings
    #   URLs of the requests still pending.
    #
    def initialize(url, pendings = [])
      @url = url
      @pendings = pendings
      super()
    end

    #
    # Explains that the page didn't load in time, naming the requests that
    # were still pending.
    #
    # @return [String]
    #
    def message
      target = @url || "the page"
      if @pendings.empty?
        "Timed out waiting for #{target} to load. The page took too long, setting the :timeout option to a higher " \
          "value might help."
      else
        "Timed out waiting for #{target} to load, still pending: #{@pendings.join(', ')}. If they're expected to be " \
          "slow, setting the :timeout option to a higher value might help, otherwise block them with network.blacklist."
      end
    end
  end

  # Raised when the browser process doesn't produce a websocket URL within
  # the configured `:process_timeout`.
  class ProcessTimeoutError < Error
    attr_reader :output

    def initialize(timeout, output)
      @output = output
      super("Browser did not produce websocket url within #{timeout} seconds, try to increase `:process_timeout`. " \
            "See https://docs.rubycdp.com/docs/ferrum/customization")
    end
  end

  # Raised when connecting to an already running browser, but its
  # `/json/version` endpoint doesn't answer with the websocket url.
  class NoWebSocketUrlError < Error
    attr_reader :url, :status

    def initialize(url, status = nil)
      @url = url
      @status = status
      reason = status ? "answered #{status}" : "didn't answer with JSON"
      super("Couldn't get a websocket url out of #{url}, `/json/version` there #{reason}. " \
            "Check the browser is reachable at that url and that any credentials it needs are part of it")
    end
  end

  # Raised when the connection to the browser is lost, because the browser
  # crashed, was closed, or the websocket dropped.
  class DeadBrowserError < Error
    def initialize(message = "Lost the connection to the browser, it crashed or was closed")
      super
    end
  end

  # Raised when a node keeps moving between attempts to interact with it,
  # e.g. while trying to click or hover it.
  class NodeMovingError < Error
    def initialize(node, prev, current)
      @node = node
      @prev = prev
      @current = current
      super(message)
    end

    #
    # Explains that the node moved between attempts to interact with it.
    #
    # @return [String]
    #
    def message
      "#{@node.inspect} keeps moving, it was at #{@prev.inspect} and then at #{@current.inspect}"
    end
  end

  # Raised when the content quads (coordinates) for a node cannot be computed.
  class CoordinatesNotFoundError < Error
    def initialize(message = "Could not compute content quads")
      super
    end
  end

  # Raised when the `:format` option passed to a screenshot call is not one
  # of the supported formats.
  class InvalidScreenshotFormatError < Error
    def initialize(format)
      valid_formats = Page::Screenshot::SUPPORTED_SCREENSHOT_FORMAT.join(" | ")
      super("Invalid value #{format} for option `:format` (#{valid_formats})")
    end
  end

  # Raised when the browser returns an error response over CDP. Wraps the
  # raw response so callers can inspect its code and data.
  class BrowserError < Error
    attr_reader :response

    def initialize(response)
      @response = response
      super(response["message"])
    end

    #
    # Error code from the raw CDP error response.
    #
    # @return [Integer, nil]
    #
    def code
      response["code"]
    end

    #
    # Additional data from the raw CDP error response.
    #
    # @return [Object, nil]
    #
    def data
      response["data"]
    end
  end

  # Raised when an evaluated script returns a value nested too deeply for
  # Chrome to serialize, around 100 levels.
  class ResultTooDeepError < BrowserError
    def initialize(response)
      super(response.merge("message" => "The result is nested too deeply to be serialized, return less of it or " \
                                        "use evaluate_handle"))
    end
  end

  # Raised when the browser reports that a DOM node no longer exists.
  class NodeNotFoundError < BrowserError; end

  # Raised when there's no JavaScript execution context available to run a
  # command against, e.g. because the frame isn't attached.
  class NoExecutionContextError < BrowserError
    def initialize(response = nil)
      super(response || { "message" => "There's no JavaScript context to run in, the frame is detached or navigating" })
    end
  end

  # Raised when a {Node} or {RemoteObject} passed to JavaScript belongs to
  # another execution context than the one the script runs in: a previous
  # page, or another isolated world.
  class ForeignObjectError < BrowserError; end

  # Raised when the page navigates or closes, or the frame goes away, while a
  # command is running, e.g. while an evaluated script awaits a promise. The
  # command isn't retried, as it may have already taken effect.
  class ExecutionContextDestroyedError < BrowserError
    def initialize(response)
      super(response.merge("message" => "The execution context was destroyed while the command was running, most " \
                                        "likely because of a navigation"))
    end
  end

  # Raised when JavaScript evaluated in the page throws an exception. Carries
  # the JS exception's class name, message, and stack trace.
  class JavaScriptError < BrowserError
    attr_reader :class_name, :message, :stack_trace

    def initialize(response)
      @class_name, @message = response["exception"]&.values_at("className", "description")
      @message ||= [response["text"], response.dig("exception", "value")].compact.join(" ")
      @stack_trace = response["stackTrace"]
      super(response.merge("message" => @message))
    end
  end
end

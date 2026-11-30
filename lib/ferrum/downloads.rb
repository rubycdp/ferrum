# frozen_string_literal: true

require "ferrum/download"
require "ferrum/downloads/collection"

module Ferrum
  #
  # The downloads of a {Context}: where and whether its pages save files, set
  # with {#set_behavior}, and every file any of its pages downloads.
  # `page.downloads` has only the downloads of one page.
  #
  class Downloads
    include Collection

    BEHAVIORS = { deny: "deny", allow: "allow", allow_and_name: "allowAndName", default: "default" }.freeze
    PATH_BEHAVIORS = %i[allow allow_and_name].freeze

    #
    # @param [Client] client
    #
    # @param [String, nil] context_id
    #   `nil` for the browser's implicit context.
    #
    # @api private
    #
    def initialize(client, context_id)
      @client = client
      @context_id = context_id
      init_collection
    end

    #
    # Sets where and whether every page of the context saves the files it downloads.
    #
    # @param [String, nil] save_path
    #   Absolute path to the directory downloads are saved to, required for
    #   `:allow` and `:allow_and_name`.
    #
    # @param [:deny, :allow, :allow_and_name, :default] behavior
    #   `:allow_and_name` names every file after its {Download#guid},
    #   `:default` is Chrome's own behavior.
    #
    # @return [nil]
    #
    # @raise [ArgumentError]
    #   If the behavior is unknown, or the path is missing or isn't absolute.
    #
    # @raise [TimeoutError]
    #
    # @example
    #   browser.downloads.set_behavior(save_path: "/tmp/downloads")
    #   context.downloads.set_behavior(behavior: :deny)
    #
    def set_behavior(save_path: nil, behavior: :allow)
      validate_behavior(save_path, behavior.to_sym)

      params = { behavior: BEHAVIORS[behavior.to_sym], eventsEnabled: true }
      params[:downloadPath] = save_path if save_path
      params[:browserContextId] = @context_id if @context_id
      @client.command("Browser.setDownloadBehavior", timeout: @client.timeout, **params)
      nil
    end

    private

    def validate_behavior(save_path, behavior)
      unless BEHAVIORS.key?(behavior)
        raise ArgumentError, "Unknown behavior #{behavior.inspect}, use #{BEHAVIORS.keys.map(&:inspect).join(' | ')}"
      end

      if save_path.nil?
        raise ArgumentError, "Supply `:save_path` for #{behavior.inspect}" if PATH_BEHAVIORS.include?(behavior)
      elsif !Pathname.new(save_path.to_s).absolute?
        raise ArgumentError, "Supply absolute path for `:save_path` option"
      end
    end
  end
end

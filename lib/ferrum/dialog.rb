# frozen_string_literal: true

module Ferrum
  #
  # Represents a JavaScript dialog (`alert`, `confirm`, `prompt` or
  # `beforeunload`) shown by the page. Instances are yielded to blocks
  # registered with `page.on(:dialog)`, and can be accepted (optionally with
  # a prompt's text) or dismissed.
  #
  class Dialog
    attr_reader :message, :default_prompt

    def initialize(page, params)
      @page = page
      @message = params["message"]
      @default_prompt = params["defaultPrompt"]
      @handled = false
    end

    #
    # Whether the dialog was accepted or dismissed.
    #
    # @return [Boolean]
    #
    def handled?
      @handled
    end

    #
    # Accepts the dialog, with the given text or the prompt's default text if
    # there is one.
    #
    # @param [String, nil] prompt_text
    #
    # @return [nil]
    #
    # @raise [TimeoutError]
    #
    # @example
    #   browser = Ferrum::Browser.new
    #   browser.on(:dialog) do |dialog|
    #     if dialog.match?(/bla-bla/)
    #       dialog.accept
    #     else
    #       dialog.dismiss
    #     end
    #   end
    #   browser.go_to("https://google.com")
    #
    def accept(prompt_text = nil)
      options = { accept: true }
      response = prompt_text || default_prompt
      options.merge!(promptText: response) if response
      @handled = true
      @page.command("Page.handleJavaScriptDialog", slowmoable: true, **options)
      nil
    end

    #
    # Dismisses the dialog.
    #
    # @return [nil]
    #
    # @raise [TimeoutError]
    #
    # @example
    #   browser = Ferrum::Browser.new
    #   browser.on(:dialog) do |dialog|
    #     if dialog.match?(/bla-bla/)
    #       dialog.accept
    #     else
    #       dialog.dismiss
    #     end
    #   end
    #   browser.go_to("https://google.com")
    #
    def dismiss
      @handled = true
      @page.command("Page.handleJavaScriptDialog", slowmoable: true, accept: false)
      nil
    end

    #
    # Whether the dialog's message matches the given pattern.
    #
    # @param [Regexp, String] pattern
    #   A regexp matched against the message, or a string checked for inclusion in it.
    #
    # @return [Boolean]
    #
    def match?(pattern)
      return message.match?(pattern) if pattern.is_a?(Regexp)

      message.include?(pattern.to_s)
    end
  end
end

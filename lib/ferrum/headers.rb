# frozen_string_literal: true

module Ferrum
  #
  # Manages the extra HTTP headers a page sends with its requests, via the
  # CDP `Network.setExtraHTTPHeaders` command. A `User-Agent` or
  # `Accept-Language` header only changes what requests send; use
  # {Network#emulate} to change what `navigator` reports too.
  #
  class Headers
    def initialize(page)
      @page = page
      @headers = {}
    end

    #
    # Returns all headers.
    #
    # @return [Hash{String => String}]
    #
    def get
      @headers
    end

    #
    # Replaces all headers with the given ones.
    #
    # @param [Hash{String => String}] headers
    #   Key-value pairs, for example `"User-Agent" => "Browser"`.
    #
    # @return [nil]
    #
    # @raise [TimeoutError]
    #
    def set(headers)
      @headers = {}
      add(headers)
    end

    #
    # Clears all headers.
    #
    # @return [nil]
    #
    # @raise [TimeoutError]
    #
    def clear
      @headers = {}
      @page.command("Network.setExtraHTTPHeaders", headers: @headers)
      nil
    end

    #
    # Adds the given headers to the ones already set.
    #
    # @param [Hash{String => String}] headers
    #   Key-value pairs, for example `"Referer" => "http://example.com"`.
    #
    # @return [nil]
    #
    # @raise [TimeoutError]
    #
    def add(headers)
      @headers.merge!(headers)
      @page.command("Network.setExtraHTTPHeaders", headers: @headers)
      nil
    end
  end
end

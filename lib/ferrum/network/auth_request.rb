# frozen_string_literal: true

require "ferrum/network/request_params"

module Ferrum
  class Network
    #
    # Represents an HTTP authentication challenge (basic or digest auth
    # prompt) raised by the browser via `Fetch.authRequired`, which can be
    # answered with credentials or canceled.
    #
    class AuthRequest
      include RequestParams

      # The id of the paused request, the `requestId` that `Fetch` commands take.
      #
      # @return [String]
      #
      # @note The writer is a private API, Ferrum sets it.
      attr_reader :id

      # @note The writer is a private API, Ferrum sets it.
      attr_reader :frame_id, :resource_type

      # @api private
      attr_writer :id, :frame_id, :resource_type

      def initialize(page, params)
        @page = page
        @params = params
        @id = params["requestId"]
        @frame_id = params["frameId"]
        @resource_type = params["resourceType"]
        @request = params["request"]
        @handled = false
      end

      #
      # Whether the challenge was answered or canceled.
      #
      # @return [Boolean]
      #
      def handled?
        @handled
      end

      #
      # Whether this request is for the navigation of a frame, as opposed
      # to a subresource (script, image, XHR, etc.).
      #
      # @return [Boolean]
      #
      def navigation_request?
        resource_type == "Document"
      end

      #
      # Whether the authentication challenge's source matches the given
      # type.
      #
      # @param [String, Symbol] source
      #   One of `:server` or `:proxy`.
      #
      # @return [Boolean]
      #
      def auth_challenge?(source)
        @params.dig("authChallenge", "source")&.downcase&.to_s == source.to_s
      end

      #
      # Responds to the authentication challenge, e.g. with credentials or by
      # canceling it.
      #
      # @param [Hash] options
      #
      # @option options [String] :response
      #   One of `"Default"`, `"CancelAuth"`, or `"ProvideCredentials"`.
      #
      # @option options [String] :username
      #
      # @option options [String] :password
      #
      def continue(**options)
        options = options.merge(requestId: id)
        @handled = true
        @page.command("Fetch.continueWithAuth", **options)
      end

      #
      # Cancels the authentication challenge, so the request completes with
      # the unauthorized response.
      #
      def abort
        continue(authChallengeResponse: { response: "CancelAuth" })
      end

      #
      # Inspects the auth request.
      #
      # @return [String]
      #
      def inspect
        "#<#{self.class} " \
          "@id=#{@id.inspect} " \
          "@frame_id=#{@frame_id.inspect} " \
          "@resource_type=#{@resource_type.inspect} " \
          "@request=#{@request.inspect}>"
      end
    end
  end
end

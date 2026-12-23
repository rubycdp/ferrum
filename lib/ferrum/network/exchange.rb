# frozen_string_literal: true

module Ferrum
  class Network
    #
    # Pairs a {Request} with its eventual {Response} or {Error} (and, if
    # interception is enabled, its {InterceptedRequest}), representing the
    # full lifecycle of a single network request.
    #
    class Exchange
      # ID of the request.
      #
      # @return String
      attr_reader :id

      # The intercepted request.
      #
      # @return [InterceptedRequest, nil]
      #
      # @note The writer is a private API, Ferrum sets it.
      attr_reader :intercepted_request

      # @api private
      attr_writer :intercepted_request

      # The request object.
      #
      # @return [Request, nil]
      #
      # @note The writer is a private API, Ferrum sets it.
      attr_reader :request

      # @api private
      attr_writer :request

      # The response object.
      #
      # @return [Response, nil]
      #
      # @note The writer is a private API, Ferrum sets it.
      attr_reader :response

      # @api private
      attr_writer :response

      # The error object.
      #
      # @return [Error, nil]
      #
      # @note The writer is a private API, Ferrum sets it.
      attr_reader :error

      # @api private
      attr_writer :error

      # Determines if the network exchange is unknown because its context was
      # lost.
      #
      # @return Boolean
      #
      # @note The writer is a private API, Ferrum sets it.
      attr_reader :unknown

      # @api private
      attr_writer :unknown

      # The raw `Network.requestWillBeSentExtraInfo` params for the request,
      # if it arrived before `request` was set.
      #
      # @return [Hash, nil]
      #
      # @api private
      attr_reader :request_extra_info

      # @api private
      attr_writer :request_extra_info

      #
      # Initializes the network exchange.
      #
      # @param [Page] page
      #
      # @param [String] id
      #
      def initialize(page, id)
        @id = id
        @page = page
        @intercepted_request = nil
        @request = @response = @error = nil
        @request_extra_info = nil
        @unknown = false
      end

      #
      # Determines if the network exchange was caused by a page navigation
      # event.
      #
      # @param [String] frame_id
      #
      # @return [Boolean]
      #
      def navigation_request?(frame_id)
        request&.resource_type?(:document) && request&.frame_id == frame_id
      end

      #
      # The loader ID of the request.
      #
      # @return [String, nil]
      #
      def loader_id
        request&.loader_id
      end

      #
      # Determines if the network exchange has a request.
      #
      # @return [Boolean]
      #
      def blank?
        !request
      end

      #
      # Determines if the request was intercepted and blocked.
      #
      # @return [Boolean]
      #
      def blocked?
        intercepted? && intercepted_request.status?(:aborted)
      end

      #
      # Determines if the request was blocked, a response was loaded, an error
      # occurred, it's a ping or `blob:` request, or the exchange is unknown and
      # its state can't be inferred.
      #
      # @return [Boolean]
      #
      def finished?
        blocked? || response&.loaded? || !error.nil? || ping? || blob? || unknown
      end

      #
      # Determines if the network exchange isn't finished yet.
      #
      # @return [Boolean]
      #
      def pending?
        !finished?
      end

      #
      # Determines if the exchange's request was intercepted.
      #
      # @return [Boolean]
      #
      def intercepted?
        !intercepted_request.nil?
      end

      #
      # Determines if the exchange is XHR.
      #
      # @return [Boolean]
      #
      def xhr?
        !!request&.xhr?
      end

      #
      # Determines if the exchange is a redirect.
      #
      # @return [Boolean]
      #
      def redirect?
        response&.redirect?
      end

      #
      # Determines if the exchange is a ping.
      #
      # @return [Boolean]
      #
      def ping?
        !!request&.ping?
      end

      #
      # Determines if the exchange is a blob.
      #
      # @return [Boolean]
      #
      def blob?
        !!url&.start_with?("blob:")
      end

      #
      # Returns the request's URL.
      #
      # @return [String, nil]
      #
      def url
        request&.url
      end

      #
      # Converts the network exchange into a request, response, and error tuple.
      #
      # @return [Array]
      #
      def to_a
        [request, response, error]
      end

      #
      # Inspects the network exchange.
      #
      # @return [String]
      #
      def inspect
        "#<#{self.class} " \
          "@id=#{@id.inspect} " \
          "@intercepted_request=#{@intercepted_request.inspect} " \
          "@request=#{@request.inspect} " \
          "@response=#{@response.inspect} " \
          "@error=#{@error.inspect}> " \
          "@unknown=#{@unknown.inspect}>"
      end
    end
  end
end

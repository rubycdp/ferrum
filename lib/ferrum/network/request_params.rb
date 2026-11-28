# frozen_string_literal: true

module Ferrum
  class Network
    #
    # Common methods used by {Request}, {InterceptedRequest} and {AuthRequest}.
    #
    module RequestParams
      #
      # The URL for the request.
      #
      # @return [String]
      #
      def url
        @request["url"]
      end

      #
      # The URL fragment for the request.
      #
      # @return [String, nil]
      #
      def url_fragment
        @request["urlFragment"]
      end

      #
      # The request method.
      #
      # @return [String]
      #
      def method
        @request["method"]
      end

      #
      # The request headers.
      #
      # @return [Hash{String => String}]
      #
      def headers
        @request["headers"]
      end

      #
      # The optional HTTP `POST` form data.
      #
      # @return [String, nil]
      #   The HTTP `POST` form data.
      #
      def body
        @request["postData"]
      end

      #
      # The request's initial priority, one of `"VeryLow"`, `"Low"`,
      # `"Medium"`, `"High"`, or `"VeryHigh"`.
      #
      # @return [String]
      #
      def initial_priority
        @request["initialPriority"]
      end

      #
      # The request's referrer policy.
      #
      # @return [String]
      #
      def referrer_policy
        @request["referrerPolicy"]
      end

      #
      # Whether the request's URL matches the given pattern.
      #
      # @param [String, Regexp] pattern
      #   A regexp matched against the URL, or a string compared to it exactly.
      #
      # @return [Boolean]
      #
      def match?(pattern)
        case url
        when pattern
          true
        else
          false
        end
      end
    end
  end
end

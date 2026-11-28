# frozen_string_literal: true

module Ferrum
  module Interceptable
    #
    # An ordered chain of handlers for an event that has to be answered
    # exactly once, e.g. a paused request or a dialog. Handlers run in the
    # order they were added and the chain stops at the first one that handles
    # the event object, so a handler that doesn't want the object just
    # returns. An object nobody handled is passed to the default action, so
    # the chain listens to the event from the start, handlers or not.
    #
    class Chain
      # @param [#on] client
      #   Where the event comes from.
      #
      # @param [String] event
      #   The CDP event name.
      #
      # @param [#call] build
      #   Turns the event params into the object handlers receive. The object
      #   has to respond to `handled?`.
      #
      # @param [#call] default
      #   Called with the object when no handler handled it.
      def initialize(client, event, build:, default:)
        @event = event
        @build = build
        @default = default
        @handlers = Concurrent::Hash.new
        @sequence = Concurrent::AtomicFixnum.new
        client.on(event) { |params| run(params) }
      end

      #
      # Adds a handler to the end of the chain.
      #
      # @return [Integer]
      #   The id to pass to {#remove}.
      #
      def add(&block)
        @sequence.increment.tap { |id| @handlers[id] = block }
      end

      #
      # Removes a handler.
      #
      # @param [Integer] id
      #   The id returned by {#add}.
      #
      # @return [void]
      #
      def remove(id)
        @handlers.delete(id)
      end

      private

      def run(params)
        object = @build.call(params)
        @handlers.each_value do |handler|
          break if object.handled?

          call(handler, object)
        end
        @default.call(object) unless object.handled?
      end

      def call(handler, object)
        handler.call(object)
      rescue StandardError => e
        warn("Ferrum: #{@event} callback raised #{e.class}: #{e.message}\n  #{e.backtrace&.first}")
      end
    end
  end
end

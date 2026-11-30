# frozen_string_literal: true

require "ferrum/downloads"

module Ferrum
  class Page
    #
    # The downloads one page started, from its frames or from a popup it
    # opened. Where and whether they're saved is set for the whole context,
    # with `context.downloads.set_behavior`.
    #
    class Downloads
      include Ferrum::Downloads::Collection

      def initialize
        init_collection
      end
    end
  end
end

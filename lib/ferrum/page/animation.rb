# frozen_string_literal: true

module Ferrum
  class Page
    #
    # Controls the playback of CSS animations on the page via the CDP
    # [Animation](https://chromedevtools.github.io/devtools-protocol/tot/Animation/)
    # domain, allowing animations to be sped up, slowed down, or paused.
    #
    module Animation
      #
      # Returns the playback rate of CSS animations, `1` by default.
      #
      # @return [Number]
      #
      # @raise [TimeoutError]
      #
      def playback_rate
        command("Animation.getPlaybackRate")["playbackRate"]
      end

      #
      # Sets the playback rate of CSS animations.
      #
      # @param [Number] value
      #
      # @raise [TimeoutError]
      #
      # @example
      #   browser = Ferrum::Browser.new
      #   browser.playback_rate = 2000
      #   browser.go_to("https://google.com")
      #   browser.playback_rate # => 2000
      #
      def playback_rate=(value)
        command("Animation.setPlaybackRate", playbackRate: value)
      end
    end
  end
end

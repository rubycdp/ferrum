# frozen_string_literal: true

module Ferrum
  #
  # Shared by {Node} and {RemoteObject}: runs JavaScript with `this` bound to
  # the handle, on the runtime that returned it. Takes the same script shapes
  # and arguments as {Frame::Runtime#evaluate}. Arrow functions don't get
  # `this`, so use a `function` declaration when the script needs it.
  #
  module Evaluatable
    #
    # Evaluates JavaScript with `this` bound to the handle, and returns the
    # result serialized into Ruby.
    #
    # @param (see Frame::Runtime#evaluate)
    # @option (see Frame::Runtime#evaluate)
    #
    # @return [Object]
    #
    # @raise [TimeoutError]
    #
    # @example
    #   page.at_css("input").evaluate("this.value")
    #   page.at_css("input").evaluate("this.value + suffix", suffix: "!")
    #   page.evaluate_handle("new Map([[1, 'a']])").evaluate("this.get(1)") # => "a"
    #
    def evaluate(expression, *positional, **keywords)
      @runtime.evaluate_in(self, expression, positional, keywords, mode: :value)
    end

    #
    # Same as {#evaluate}, but returns a {RemoteObject} that stays in the
    # browser instead of being serialized.
    #
    # @param (see Frame::Runtime#evaluate)
    # @option (see Frame::Runtime#evaluate)
    #
    # @return [RemoteObject, Node, Object]
    #   A {Node} for a node and the value itself for a primitive.
    #
    # @raise [TimeoutError]
    #
    # @example
    #   page.at_css("form").evaluate_handle("this.dataset") # => RemoteObject
    #   page.at_css("form").evaluate_handle("this") # => Node
    #
    def evaluate_handle(expression, *positional, **keywords)
      @runtime.evaluate_in(self, expression, positional, keywords, mode: :handle)
    end

    #
    # Runs JavaScript with `this` bound to the handle, for its side effects.
    # The script is used as a function body, so multiple statements need no
    # wrapping.
    #
    # @param (see Frame::Runtime#evaluate)
    # @option (see Frame::Runtime#evaluate)
    #
    # @return [self]
    #
    # @raise [TimeoutError]
    #
    # @example
    #   page.at_css("input").execute("this.value = text", text: "hello")
    #
    def execute(expression, *positional, **keywords)
      @runtime.evaluate_in(self, expression, positional, keywords, mode: :none)
      self
    end
  end
end

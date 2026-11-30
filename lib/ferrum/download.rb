# frozen_string_literal: true

module Ferrum
  #
  # A file the page downloads, built from Chrome's `Browser.downloadWillBegin`
  # event and updated by every `Browser.downloadProgress` after it.
  #
  class Download
    STATES = { "inProgress" => :in_progress, "completed" => :completed, "canceled" => :canceled }.freeze

    #
    # @param [Hash{String => Object}] params
    #   The `Browser.downloadWillBegin` event params.
    #
    # @api private
    #
    def initialize(params)
      @params = params
    end

    #
    # The download's id, unique for the browser.
    #
    # @return [String]
    #
    def guid
      @params["guid"]
    end

    #
    # The URL the file is downloaded from.
    #
    # @return [String]
    #
    def url
      @params["url"]
    end

    #
    # The file name the server or the link suggested.
    #
    # @return [String]
    #
    def suggested_filename
      @params["suggestedFilename"]
    end

    #
    # The id of the frame that started the download.
    #
    # @return [String]
    #
    def frame_id
      @params["frameId"]
    end

    #
    # Where the file was saved, as Chrome reports it once the download is
    # completed. With `behavior: :allow_and_name` it's named after {#guid}.
    #
    # @return [String, nil]
    #
    # @example
    #   page.await_download { page.at_css("#download").click }.path # => "/tmp/downloads/file.pdf"
    #
    def path
      @params["filePath"]
    end

    #
    # @return [:in_progress, :completed, :canceled, nil]
    #   `nil` until Chrome reports progress.
    #
    def state
      STATES[@params["state"]]
    end

    #
    # @return [Boolean]
    #
    def completed?
      state == :completed
    end

    #
    # @return [Boolean]
    #
    def canceled?
      state == :canceled
    end

    #
    # Bytes received so far.
    #
    # @return [Integer, nil]
    #
    def received_bytes
      @params["receivedBytes"]
    end

    #
    # The file size, `0` when the server doesn't send one.
    #
    # @return [Integer, nil]
    #
    def total_bytes
      @params["totalBytes"]
    end

    #
    # The raw event params, merged from all events of this download.
    #
    # @return [Hash{String => Object}]
    #
    def to_h
      @params.dup
    end

    #
    # Merges a `Browser.downloadProgress` event into the download.
    #
    # @param [Hash{String => Object}] params
    #
    # @return [void]
    #
    # @api private
    #
    def update(params)
      @params = @params.merge(params)
    end

    #
    # @return [String]
    #
    def inspect
      "#<#{self.class} @guid=#{guid.inspect} @suggested_filename=#{suggested_filename.inspect} @state=#{state.inspect}>"
    end
  end
end

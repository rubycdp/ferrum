# frozen_string_literal: true

describe Ferrum::Client::WebSocket do
  # `allocate` skips the constructor so no socket connects; the ivars the send
  # path relies on are set by hand.
  subject(:web_socket) { described_class.allocate }

  # Stands in for the websocket driver and measures how many threads are inside
  # `text` at once — anything above 1 corrupts the frame stream on a real driver.
  let(:frame_probe_class) do
    Class.new do
      def initialize
        @frames = Thread::Queue.new
        @active = Concurrent::AtomicFixnum.new(0)
        @peak = Concurrent::AtomicFixnum.new(0)
      end

      def text(json)
        level = @active.increment
        @peak.update { |peak| [peak, level].max }
        sleep 0.005
        @frames << json
        @active.decrement
      end

      def frames = Array.new(@frames.size) { @frames.pop }

      def peak_concurrent_writes = @peak.value
    end
  end

  let(:frame_probe) { frame_probe_class.new }

  before do
    web_socket.instance_variable_set(:@driver, frame_probe)
    web_socket.instance_variable_set(:@mutex, Mutex.new)
    web_socket.instance_variable_set(:@encoded, [])
  end

  describe ".new" do
    it "connects to an IPv6 URL given as a String using the unbracketed hostname" do
      client_sock, server_sock = Socket.pair(:UNIX, :STREAM)
      allow(TCPSocket).to receive(:new).with("::1", 9222, connect_timeout: nil).and_return(client_sock)

      ws = described_class.new("ws://[::1]:9222/devtools/browser/1", nil, nil)
      expect(TCPSocket).to have_received(:new).with("::1", 9222, connect_timeout: nil)
    ensure
      ws&.force_close
      server_sock&.close
    end

    it "uses TLS for a wss String URL on a non-443 port" do
      client_sock, server_sock = Socket.pair(:UNIX, :STREAM)
      allow(TCPSocket).to receive(:new).with("::1", 9443, connect_timeout: nil).and_return(client_sock)
      allow(OpenSSL::SSL::SSLSocket).to receive(:new).and_raise(OpenSSL::SSL::SSLError, "handshake failed")

      expect do
        described_class.new("wss://[::1]:9443/devtools/browser/1", nil, nil)
      end.to raise_error(OpenSSL::SSL::SSLError, /handshake failed/)
    ensure
      client_sock&.close unless client_sock&.closed?
      server_sock&.close
    end
  end

  describe "#send_message" do
    it "hands the driver the message as JSON" do
      web_socket.send_message(id: 1)
      expect(frame_probe.frames).to eq(['{"id":1}'])
    end

    it "writes one frame at a time" do
      Array.new(8) { |i| Thread.new { web_socket.send_message(id: i) } }.each(&:join)
      expect(frame_probe.peak_concurrent_writes).to eq(1)
    end
  end
end

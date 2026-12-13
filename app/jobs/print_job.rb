require "socket"

# Sends a ZPL (or any raw) text to a network printer over TCP, in the background.
#
# Replaces the old native worker PrintWorker (thecore ADR 0017): same arguments, same
# behaviour. A pending PrintWorker job imported from Redis ({"class" => "PrintWorker",
# "args" => [ip, port, text]}) becomes PrintJob.perform_later(ip, port, text).
#
# Never retried (ActiveJob retries nothing unless asked), like PrintWorker's `retry: false`.
class PrintJob < ActiveJob::Base
  # Seconds to wait for the printer to accept the connection: enough for one waking from sleep
  # (PRN-010).
  CONNECT_TIMEOUT = 5

  # The installation's default queue, "notset_default" without COMPOSE_PROJECT_NAME: the only
  # queue the Solid Queue worker polls (thecore ADR 0017), chosen at each enqueue.
  queue_as { ThecoreBackgroundJobs.queue_name(:default) }

  # ip: the printer's host or address; port: its TCP port (9100 for raw ZPL); text: what to send.
  # A blank ip or port raises ArgumentError: Socket.tcp would connect to localhost (PRN-013).
  def perform(ip, port, text)
    if ip.blank? || port.blank?
      raise ArgumentError,
            "PrintJob needs the printer's ip and port (got #{ip.inspect}, #{port.inspect})"
    end

    socket = Socket.tcp(ip, port, connect_timeout: CONNECT_TIMEOUT)
    socket.write(text) # the whole text, or it raises (PRN-012)
  ensure
    socket&.close
  end
end

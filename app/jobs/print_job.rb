require "socket"

# Sends a ZPL (or any raw) text to a network printer over TCP, in the background.
#
# Replaces the old native worker PrintWorker (thecore ADR 0017): same arguments, same
# behaviour. A pending PrintWorker job imported from Redis ({"class" => "PrintWorker",
# "args" => [ip, port, text]}) becomes PrintJob.perform_later(ip, port, text).
#
# Never retried (ActiveJob retries nothing unless asked), like PrintWorker's `retry: false`.
class PrintJob < ActiveJob::Base
  queue_as "#{ENV["COMPOSE_PROJECT_NAME"]}_default".to_sym

  # ip: the printer's host or address; port: its TCP port (9100 for raw ZPL); text: what to send.
  def perform(ip, port, text)
    socket = Socket.tcp(ip, port, connect_timeout: 0.5)
    socket.send(text, 0)
  ensure
    socket&.close
  end
end

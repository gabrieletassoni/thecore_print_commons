require "socket"

# Sends a ZPL (or any raw) text to a network printer over TCP, in the background.
#
# Replaces the old native worker PrintWorker (thecore ADR 0017): same arguments, same
# behaviour. A pending PrintWorker job imported from Redis ({"class" => "PrintWorker",
# "args" => [ip, port, text]}) becomes PrintJob.perform_later(ip, port, text).
#
# Never retried (ActiveJob retries nothing unless asked), like PrintWorker's `retry: false`.
class PrintJob < ActiveJob::Base
  # The installation's default queue, "notset_default" without COMPOSE_PROJECT_NAME: the same
  # formula as ThecoreBackgroundJobs.queue_name(:default) (thecore_background_jobs >= 3.1), which
  # this gem cannot call yet while it still resolves thecore_background_jobs 3.0.
  queue_as { "#{ENV["COMPOSE_PROJECT_NAME"].presence || "notset"}_default" }

  # ip: the printer's host or address; port: its TCP port (9100 for raw ZPL); text: what to send.
  def perform(ip, port, text)
    socket = Socket.tcp(ip, port, connect_timeout: 0.5)
    socket.send(text, 0)
  ensure
    socket&.close
  end
end

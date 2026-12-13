require 'ipaddr'
require 'socket'

class Printer < ApplicationRecord
  include Api::Printer
  include RailsAdmin::Printer

  # Seconds an is_online answer is reused for the same printer at the same address (PRN-018).
  ONLINE_TTL = 30
  # A host name (RFC 1123 labels, optional trailing dot), when ip is not an IP address (PRN-015).
  HOST_NAME = /\A(?=.{1,253}\.?\z)[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)*\.?\z/i

  belongs_to :print_template, inverse_of: :printers

  validates :name, presence: true
  validates :ip, presence: true
  validates :port, presence: true
  validates :port, numericality: { only_integer: true, in: 1..65_535 }, allow_blank: true
  validates :print_template, presence: true
  validate :ip_is_an_address_or_a_host_name

  # Whether the printer accepts a TCP connection at ip:port within 0.5 s (any error: false). The
  # answer is reused for ONLINE_TTL seconds per saved printer and address, so a list of printers
  # costs one probe per printer per period (PRN-018); an unsaved printer is probed every time.
  def is_online
    return probe_online if id.nil?

    now = self.class.online_clock
    cached = cached_online(now)
    return cached unless cached.nil?

    probe_online.tap { |answer| self.class.online_cache[id] = [now, [ip, port], answer] }
  end

  def self.online_cache
    @online_cache ||= Concurrent::Map.new
  end

  def self.clear_online_cache
    online_cache.clear
  end

  def self.online_clock
    Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end

  private

  # The cached answer for this printer at its current address, nil when missing or older than
  # ONLINE_TTL.
  def cached_online(now)
    at, address, online = self.class.online_cache[id]
    online if address == [ip, port] && now - at < ONLINE_TTL
  end

  def probe_online
    Socket.tcp(ip, port, connect_timeout: 0.5).close
    true
  rescue StandardError
    false
  end

  def ip_is_an_address_or_a_host_name
    return if ip.blank? || HOST_NAME.match?(ip) || ip_address?(ip)

    errors.add(:ip, :not_an_address)
  end

  def ip_address?(value)
    IPAddr.new(value)
    true
  rescue IPAddr::Error
    false
  end
end

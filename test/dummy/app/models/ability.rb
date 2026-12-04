# Every Thecore host defines Ability; thecore_auth_commons extends it at boot.
class Ability
  include CanCan::Ability

  def initialize(user); end
end

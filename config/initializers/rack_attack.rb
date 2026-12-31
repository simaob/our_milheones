# Limits sign-in attempts and password resets, and refuses scanners looking for
# secrets, PHP and WordPress (see "Scanners and sign-in attempts" in the README).
RobotBouncer::Rules.limit_sign_ins

# With or without a format, such as .json, it reaches the same action.
Rack::Attack.throttle("password_resets/ip", limit: 5, period: 1.hour) do |request|
  request.ip if request.post? && request.path.match?(%r{\A/users/password(\.[^/]+)?\z})
end

RobotBouncer::Rules.block_scanners
RobotBouncer::Rules.log_refusals

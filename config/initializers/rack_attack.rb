# Limits sign-in attempts, and refuses scanners looking for secrets, PHP and
# WordPress (see "Scanners and sign-in attempts" in the README).
RobotBouncer::Rules.limit_sign_ins
RobotBouncer::Rules.block_scanners
RobotBouncer::Rules.log_refusals

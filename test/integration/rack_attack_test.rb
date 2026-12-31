require "test_helper"

# See config/initializers/rack_attack.rb. The rules are on in every test, but
# counting needs a cache that keeps something, which the tests' doesn't.
class RackAttackTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @user = users(:two)
    @user.update!(password: "right-password")
    @store = Rack::Attack.cache.store
    Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
    freeze_time
  end

  teardown { Rack::Attack.cache.store = @store }

  test "the eleventh attempt at an account in ten minutes is refused, even with the right password" do
    10.times do
      sign_in password: "wrong"
      assert_response :success
    end

    sign_in
    assert_response :too_many_requests
    sign_in email: " #{@user.email.upcase} "
    assert_response :too_many_requests

    get root_path
    assert_redirected_to new_user_session_path
  end

  test "the limit leaves other people, other addresses and the form alone, and ends after ten minutes" do
    11.times { sign_in password: "wrong" }
    assert_response :too_many_requests

    get new_user_session_path
    assert_response :success
    sign_in email: users(:one).email, password: "wrong"
    assert_response :success
    sign_in from: "203.0.113.6"
    assert_redirected_to root_path
    reset!

    travel 10.minutes
    sign_in
    assert_redirected_to root_path
  end

  test "the forty-first attempt from one address is refused, whoever it's for" do
    40.times { |n| sign_in email: "person#{n}@example.com" }
    assert_response :success

    sign_in
    assert_response :too_many_requests
  end

  test "the sixth password reset asked for in an hour from one address is refused, and signing in isn't" do
    5.times { |n| ask_for_reset email: "person#{n}@example.com" }
    assert_redirected_to new_user_session_path

    assert_no_emails { ask_for_reset }
    assert_response :too_many_requests
    ask_for_reset path: "/users/password.json"
    assert_response :too_many_requests

    get new_user_password_path
    assert_response :success
    assert_emails(1) { ask_for_reset from: "203.0.113.6" }
    sign_in
    assert_redirected_to root_path
    reset!

    travel 1.hour
    assert_emails(1) { ask_for_reset }
  end

  test "an address only scanners ask for is refused, and logged" do
    log = capture_log { get "/.env" }

    assert_response :forbidden
    assert_match "Rack::Attack blocklist fail2ban scanners ip=127.0.0.1 GET /.env", log
  end

  test "three of them refuse everything from that address for an hour, and nothing from others" do
    2.times { get "/wp-login.php" }
    get new_user_session_path
    assert_response :success

    get "/.git/config"
    get new_user_session_path
    assert_response :forbidden
    get new_user_session_path, env: { "REMOTE_ADDR" => "203.0.113.6" }
    assert_response :success

    travel 1.hour
    get new_user_session_path
    assert_response :success
  end

  private
    def sign_in(email: @user.email, password: "right-password", from: "127.0.0.1")
      post user_session_path, params: { user: { email: email, password: password } }, env: { "REMOTE_ADDR" => from }
    end

    def ask_for_reset(email: @user.email, path: user_password_path, from: "127.0.0.1")
      post path, params: { user: { email: email } }, env: { "REMOTE_ADDR" => from }
    end

    def capture_log
      output = StringIO.new
      logger = ActiveSupport::Logger.new(output)
      Rails.logger.broadcast_to(logger)
      yield
      output.string
    ensure
      Rails.logger.stop_broadcasting_to(logger)
    end
end

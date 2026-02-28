class PasswordResetMailer < ApplicationMailer
  def reset_instructions(user, token)
    @user = user
    @token = token
    mail(to: user.email, subject: "Reset your Attunedd password")
  end
end

require "rails_helper"

RSpec.describe User, type: :model do
  describe "validations" do
    it "有効な属性であれば有効であること" do
      user = User.new(
        name: "テストユーザー",
        email: "test@example.com",
        password: "password123",
        password_confirmation: "password123"
      )

      expect(user).to be_valid
    end

    it "FactoryBotで有効なユーザーを生成できること" do
      user = build(:user)

      expect(user).to be_valid
    end

    it "名前が空の場合は無効であること" do
      user = build(:user, name: nil)

      expect(user).not_to be_valid
      expect(user.errors[:name]).to be_present
    end

    it "名前が50文字を超える場合は無効であること" do
      user = build(:user, name: "あ" * 51)

      expect(user).not_to be_valid
      expect(user.errors[:name]).to be_present
    end

    it "メールアドレスが空の場合は無効であること" do
      user = build(:user, email: nil)

      expect(user).not_to be_valid
      expect(user.errors[:email]).to be_present
    end

    it "メールアドレスの形式が不正な場合は無効であること" do
      user = build(:user, email: "invalid-email")

      expect(user).not_to be_valid
      expect(user.errors[:email]).to be_present
    end

    it "メールアドレスの前後の空白を除去し小文字に統一すること" do
      user = build(:user, email: " TEST@EXAMPLE.COM ")

      user.valid?

      expect(user.email).to eq("test@example.com")
    end

    it "同じメールアドレスでは登録できないこと" do
      existing_user = create(:user)
      duplicate_user = build(:user, email: existing_user.email.upcase)

      expect(duplicate_user).not_to be_valid
      expect(duplicate_user.errors[:email]).to be_present
    end

    it "パスワードが空の場合は無効であること" do
      user = build(:user, password: nil, password_confirmation: nil)

      expect(user).not_to be_valid
      expect(user.errors[:password]).to be_present
    end

    it "パスワードが8文字未満の場合は無効であること" do
      user = build(:user, password: "1234567", password_confirmation: "1234567")

      expect(user).not_to be_valid
      expect(user.errors[:password]).to be_present
    end

    it "パスワードが128文字を超える場合は無効であること" do
      password = "a" * 129
      user = build(:user, password:, password_confirmation: password)

      expect(user).not_to be_valid
      expect(user.errors[:password]).to be_present
    end

    it "パスワード確認が空の場合は無効であること" do
      user = build(:user, password_confirmation: nil)

      expect(user).not_to be_valid
      expect(user.errors[:password_confirmation]).to be_present
    end

    it "パスワードとパスワード確認が一致しない場合は無効であること" do
      user = build(:user, password_confirmation: "different_password")

      expect(user).not_to be_valid
      expect(user.errors[:password_confirmation]).to be_present
    end

    it "タスク表示形式の初期値がlistであること" do
      user = build(:user)

      expect(user.last_selected_task_view).to eq("list")
    end

    it "許可されたタスク表示形式であれば有効であること" do
      %w[list kanban calendar].each do |view|
        user = build(:user, last_selected_task_view: view)

        expect(user).to be_valid
      end
    end

    it "許可されていないタスク表示形式では無効であること" do
      user = build(:user, last_selected_task_view: "invalid")

      expect(user).not_to be_valid
      expect(user.errors[:last_selected_task_view]).to be_present
    end

    it "タスク表示形式が空の場合は無効であること" do
      user = build(:user, last_selected_task_view: nil)

      expect(user).not_to be_valid
      expect(user.errors[:last_selected_task_view]).to be_present
    end

    it "タスク一覧ソート条件の初期値がmanualであること" do
      user = build(:user)

      expect(user.last_selected_task_sort).to eq("manual")
    end

    it "許可されたタスク一覧ソート条件であれば有効であること" do
      %w[manual due_date priority status created_at].each do |sort|
        user = build(:user, last_selected_task_sort: sort)

        expect(user).to be_valid
      end
    end

    it "許可されていないタスク一覧ソート条件では無効であること" do
      user = build(:user, last_selected_task_sort: "invalid")

      expect(user).not_to be_valid
      expect(user.errors[:last_selected_task_sort]).to be_present
    end

    it "タスク一覧ソート条件が空の場合は無効であること" do
      user = build(:user, last_selected_task_sort: nil)

      expect(user).not_to be_valid
      expect(user.errors[:last_selected_task_sort]).to be_present
    end
  end

  describe "task display preferences" do
    it "タスク表示形式とソート条件が保存されること" do
      user = create(:user)

      user.update!(
        last_selected_task_view: "kanban",
        last_selected_task_sort: "priority"
      )

      expect(user.reload.last_selected_task_view).to eq("kanban")
      expect(user.last_selected_task_sort).to eq("priority")
    end

    it "ユーザーごとにタスク表示形式とソート条件が独立していること" do
      first_user = create(
        :user,
        last_selected_task_view: "kanban",
        last_selected_task_sort: "priority"
      )
      second_user = create(
        :user,
        last_selected_task_view: "calendar",
        last_selected_task_sort: "due_date"
      )

      expect(first_user.last_selected_task_view).to eq("kanban")
      expect(first_user.last_selected_task_sort).to eq("priority")
      expect(second_user.last_selected_task_view).to eq("calendar")
      expect(second_user.last_selected_task_sort).to eq("due_date")
    end
  end

  describe "confirmation instructions" do
    it "ユーザー登録時に確認メールの送信日時が保存されること" do
      user = create(:user, confirmed_at: nil)

      expect(user.confirmation_instructions_sent_at).to be_present
    end

    it "確認メールの再送時に送信日時が更新されること" do
      user = create(:user, confirmed_at: nil)
      user.update!(confirmation_instructions_sent_at: 1.hour.ago)

      user.resend_confirmation_instructions

      expect(user.reload.confirmation_instructions_sent_at)
        .to be_within(1.second).of(Time.current)
    end
  end

  describe "confirmable" do
    it "メールアドレス未確認のユーザーは認証できないこと" do
      user = create(:user, confirmed_at: nil)

      expect(user).not_to be_active_for_authentication
    end

    it "確認期限内であればメールアドレスを確認できること" do
      user = create(:user, confirmed_at: nil)
      user.update_column(:confirmation_sent_at, 2.days.ago)

      expect(user.confirm).to be(true)
      expect(user.reload).to be_confirmed
    end

    it "確認期限を過ぎるとメールアドレスを確認できないこと" do
      user = create(:user, confirmed_at: nil)
      user.update_column(:confirmation_sent_at, 4.days.ago)

      expect(user.confirm).to be(false)
      expect(user.reload).not_to be_confirmed
    end
  end

  describe "lockable" do
    it "認証失敗が5回に達するとアカウントがロックされること" do
      user = create(:user, confirmed_at: Time.current)

      5.times do
        user.valid_for_authentication? { false }
      end

      expect(user.reload).to be_access_locked
    end

    it "ロックから30分経過するとアカウントが解除されること" do
      user = create(:user, confirmed_at: Time.current)
      user.lock_access!
      user.update!(locked_at: 31.minutes.ago)

      user.valid_for_authentication? { true }

      expect(user.reload).not_to be_access_locked
    end
  end

  describe "recoverable" do
    it "パスワード再設定の有効期限内であれば有効であること" do
      user = build(:user, reset_password_sent_at: 5.hours.ago)

      expect(user.reset_password_period_valid?).to be(true)
    end

    it "パスワード再設定の有効期限を過ぎると無効になること" do
      user = build(:user, reset_password_sent_at: 7.hours.ago)

      expect(user.reset_password_period_valid?).to be(false)
    end
  end

  describe "associations" do
    it "最後に選択したチームを関連付けられること" do
      team = create(:team)
      user = create(:user, last_selected_team: team)

      expect(user.last_selected_team).to eq(team)
    end

    it "最後に選択したチームが未設定でも有効であること" do
      user = build(:user, last_selected_team: nil)

      expect(user).to be_valid
    end
  end
end

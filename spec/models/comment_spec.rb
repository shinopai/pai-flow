require "rails_helper"

RSpec.describe Comment, type: :model do
  describe "validations" do
    it "FactoryBotで有効なCommentを生成できること" do
      comment = build(:comment)

      expect(comment).to be_valid
    end

    it "taskが未設定の場合は無効であること" do
      team_membership = create(:team_membership)
      comment = build(
        :comment,
        task: nil,
        team_membership:
      )

      expect(comment).not_to be_valid
      expect(comment.errors[:task]).to be_present
    end

    it "team_membershipが未設定の場合は無効であること" do
      comment = build(:comment, team_membership: nil)

      expect(comment).not_to be_valid
      expect(comment.errors[:team_membership]).to be_present
    end

    it "bodyが未設定の場合は無効であること" do
      comment = build(:comment, body: nil)

      expect(comment).not_to be_valid
      expect(comment.errors[:body]).to be_present
    end

    it "bodyが空文字の場合は無効であること" do
      comment = build(:comment, body: "")

      expect(comment).not_to be_valid
      expect(comment.errors[:body]).to be_present
    end

    it "bodyが1000文字の場合は有効であること" do
      comment = build(:comment, body: "あ" * 1000)

      expect(comment).to be_valid
    end

    it "bodyが1000文字を超える場合は無効であること" do
      comment = build(:comment, body: "あ" * 1001)

      expect(comment).not_to be_valid
      expect(comment.errors[:body]).to be_present
    end
  end

  describe "associations" do
    it "Taskに所属すること" do
      task = create(:task)
      comment = create(:comment, task:)

      expect(comment.task).to eq(task)
    end

    it "TeamMembershipに所属すること" do
      team_membership = create(:team_membership)
      comment = create(:comment, team_membership:)

      expect(comment.team_membership).to eq(team_membership)
    end
  end

  describe "#display_author_name" do
    it "所属中の投稿者はユーザー名を返すこと" do
      comment = create(:comment)

      expect(comment.display_author_name).to eq(comment.team_membership.user.name)
    end

    it "投稿者のユーザー名が変更された場合は変更後の名前を返すこと" do
      comment = create(:comment)
      user = comment.team_membership.user
      user.update!(name: "変更後のユーザー名")

      expect(comment.display_author_name).to eq("変更後のユーザー名")
    end

    it "退出済みの投稿者は「チーム離脱済み」を返すこと" do
      comment = create(:comment)
      comment.team_membership.update!(
        status: "left",
        left_at: Time.current
      )

      expect(comment.display_author_name).to eq("チーム離脱済み")
    end
  end
end

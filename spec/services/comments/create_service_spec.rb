# frozen_string_literal: true

require "rails_helper"

RSpec.describe Comments::CreateService do
  let(:team) { create(:team) }
  let(:user) { create(:user) }
  let(:membership) do
    create(:team_membership, team: team, user: user, role: "owner")
  end
  let(:project) { create(:project, team: team) }
  let(:task) { create(:task, project: project) }

  describe ".call" do
    context "Ownerの場合" do
      it "コメントを作成する" do
        membership

        expect do
          described_class.call(
            task: task,
            user: user,
            attributes: { body: "新しいコメント" }
          )
        end.to change(Comment, :count).by(1)

        comment = Comment.last

        expect(comment.body).to eq("新しいコメント")
        expect(comment.task).to eq(task)
        expect(comment.team_membership).to eq(membership)
      end
    end

    context "Memberの場合" do
      it "コメントを作成する" do
        membership.update!(role: "member")

        expect do
          described_class.call(
            task: task,
            user: user,
            attributes: { body: "新しいコメント" }
          )
        end.to change(Comment, :count).by(1)
      end
    end

    context "Guestの場合" do
      it "コメントを作成せずエラーを返す" do
        membership.update!(role: "guest")

        expect do
          described_class.call(
            task: task,
            user: user,
            attributes: { body: "不正なコメント" }
          )
        end.to raise_error(ActiveRecord::RecordInvalid)

        expect(Comment.count).to eq(0)
      end
    end

    context "チームに所属していない場合" do
      it "コメントを作成せずエラーを返す" do
        expect do
          described_class.call(
            task: task,
            user: user,
            attributes: { body: "不正なコメント" }
          )
        end.to raise_error(ActiveRecord::RecordInvalid)

        expect(Comment.count).to eq(0)
      end
    end

    context "所属状態がleftの場合" do
      before do
        membership.update!(
          status: "left",
          left_at: Time.current
        )
      end

      it "コメントを作成せずエラーを返す" do
        expect do
          described_class.call(
            task: task,
            user: user,
            attributes: { body: "不正なコメント" }
          )
        end.to raise_error(ActiveRecord::RecordInvalid)

        expect(Comment.count).to eq(0)
      end
    end

    context "アーカイブ済みプロジェクトの場合" do
      before do
        project.update!(archived_at: Time.current)
        membership
      end

      it "コメントを作成せずエラーを返す" do
        expect do
          described_class.call(
            task: task,
            user: user,
            attributes: { body: "不正なコメント" }
          )
        end.to raise_error(ActiveRecord::RecordInvalid)

        expect(Comment.count).to eq(0)
      end
    end

    context "不正な本文の場合" do
      before do
        membership
      end

      it "空の本文では作成しない" do
        expect do
          described_class.call(
            task: task,
            user: user,
            attributes: { body: "" }
          )
        end.to raise_error(ActiveRecord::RecordInvalid)

        expect(Comment.count).to eq(0)
      end

      it "1000文字を超える本文では作成しない" do
        expect do
          described_class.call(
            task: task,
            user: user,
            attributes: { body: "あ" * 1001 }
          )
        end.to raise_error(ActiveRecord::RecordInvalid)

        expect(Comment.count).to eq(0)
      end
    end
  end
end

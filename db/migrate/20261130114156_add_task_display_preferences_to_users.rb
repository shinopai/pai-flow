class AddTaskDisplayPreferencesToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.string :last_selected_task_view, null: false, default: "list"
      t.string :last_selected_task_sort, null: false, default: "manual"
    end
  end
end

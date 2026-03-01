class AddDemographicsToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :age, :integer
    add_column :users, :gender, :string
    add_column :users, :height_cm, :integer
    add_column :users, :weight_kg, :decimal, precision: 5, scale: 1
  end
end

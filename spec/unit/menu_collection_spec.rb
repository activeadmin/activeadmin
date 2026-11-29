# frozen_string_literal: true
require "rails_helper"

RSpec.describe ActiveAdmin::MenuCollection do
  let(:menus) { ActiveAdmin::MenuCollection.new }

  describe "#add" do
    it "should initialize a new menu when first item" do
      menus.add :default, label: "Hello World"

      expect(menus.fetch(:default).items.size).to eq 1
      expect(menus.fetch(:default)["Hello World"]).to be_an_instance_of(ActiveAdmin::MenuItem)
    end

    it "should add items to an existing menu" do
      menus.add :default, label: "Hello World"
      menus.add :default, label: "Hello World Again"

      expect(menus.fetch(:default).items.size).to eq 2
    end
  end

  describe "#clear!" do
    it "should remove all menus" do
      menus.add :default, label: "Hello World"

      menus.clear!

      expect do
        menus.fetch(:non_default_menu)
      end.to raise_error(ActiveAdmin::NoMenuError)
    end
  end

  describe "#exists?" do
    it "tracks a menu from creation through clearing" do
      expect(menus.exists?(:reports)).to be(false)

      menus.add :reports, label: "Sales"

      expect(menus.exists?(:reports)).to be(true)
      expect(menus.exists?(:missing)).to be(false)

      menus.clear!

      expect(menus.exists?(:reports)).to be(false)
    end
  end

  describe "#menu" do
    it "returns the configured menu when called without a block" do
      configured_menu = menus.menu(:reports) do |menu|
        menu.add label: "Sales", url: "/sales"
      end

      menu = menus.menu(:reports)

      expect(menu).to equal(configured_menu)
      expect(menu["Sales"].url).to eq("/sales")
    end
  end

  describe "#on_build" do
    it "runs a callback when fetching a menu" do
      menus.on_build do |m|
        m.add :default, label: "Hello World"
      end

      expect(menus.fetch(:default)["Hello World"]).to_not eq nil
    end

    it "re-runs the callbacks when the menu is cleared" do
      menus.on_build do |m|
        m.add :default, label: "Hello World"
      end

      expect(menus.fetch(:default)["Hello World"]).to_not eq nil
      menus.clear!
      expect(menus.fetch(:default)["Hello World"]).to_not eq nil
    end
  end
end

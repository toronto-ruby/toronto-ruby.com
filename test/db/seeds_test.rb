require 'test_helper'
require 'rake'

class SeedsTest < ActiveSupport::TestCase
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?('admins:sync')
  end

  test 'running the seeds again creates no events' do
    load_seeds
    assert_no_difference('Event.count') { load_seeds }
  end

  test 'running the seeds again keeps an edited event' do
    load_seeds
    Event.find_by!(name: 'June Edition').update!(rsvp_link: 'https://example.com/rsvp')

    assert_no_difference('Event.count') { load_seeds }
    assert_equal 'https://example.com/rsvp', Event.find_by!(name: 'June Edition').rsvp_link
  end

  private

  def load_seeds
    load Rails.root.join('db/seeds.rb')
  end
end

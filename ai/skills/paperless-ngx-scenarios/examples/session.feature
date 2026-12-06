Feature: Signing in to the document archive
  As the keeper of the project's papers
  I want to sign in and out, and see what the menu offers
  So that only the people I choose see the documents

  Scenario: The admin signs in and out
    Given I am signed in to the document archive as its admin
    Then the document archive's cookies should be safe for its scheme
    And the document archive's menu should offer "Documents"
    And the document archive's menu should offer "Settings"
    When I sign out of the document archive
    Then I should be signed out of the document archive

  Scenario: Dark mode
    Given I am signed in to the document archive as its admin
    When I turn dark mode on in the document archive's settings
    Then the document archive should be shown in dark mode
    When I turn dark mode off in the document archive's settings
    Then the document archive should be shown in the system's colours

Feature: The project's Paperless-ngx
  As the keeper of the project's papers
  I want to sign in and find the documents
  So that I know the archive works for its people

  Scenario: The admin signs in, its cookies are safe, and the menu offers the documents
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

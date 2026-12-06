Feature: The document list, shown three ways
  As the keeper of the project's papers
  I want to see the documents as a table or as cards, and find one by its title
  So that the list reads the way the task needs

  # tests/files/receipt-netting.pdf: a small PDF of the project's own (a made-up receipt with a text layer).
  Scenario: A document found by its title, in a table and in cards
    Given I am signed in to the document archive as its admin
    When I upload the document "tests/files/receipt-netting.pdf" to the document archive
    And I search the documents for "receipt" in their titles
    Then the document list should show "receipt-netting"
    When I show the documents as a table
    Then the documents should be shown as a table
    When I show the documents as large cards
    Then the documents should be shown as large cards
    When I delete the document "receipt-netting" for good
    Then the document archive should not have a document "receipt-netting"

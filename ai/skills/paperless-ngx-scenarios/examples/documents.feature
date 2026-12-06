Feature: A document uploaded, found, noted and deleted
  As the keeper of the project's papers
  I want to upload a document and find it again
  So that a paper filed today is there when someone asks for it

  # tests/files/receipt-netting.pdf: a small PDF of the project's own (a made-up receipt with a text layer).
  Scenario: A receipt uploaded, found by its words, and deleted for good
    Given I am signed in to the document archive as its admin
    When I upload the document "tests/files/receipt-netting.pdf" to the document archive
    Then the document archive should have a document "receipt-netting"
    When I search the documents for "netting"
    Then the document list should show "receipt-netting"
    When I open the document "receipt-netting"
    Then the document's content should read "Bird netting"
    When I add the note "Paid by card." to the document
    Then the document should have 1 note
    When I delete the document "receipt-netting" for good
    Then the document archive should not have a document "receipt-netting"

  Scenario: An unsaved title is not lost without a warning
    Given I am signed in to the document archive as its admin
    When I upload the document "tests/files/receipt-netting.pdf" to the document archive
    And I open the document "receipt-netting"
    And I change the document's title to "Netting receipt"
    Then the document's changes should be ready to save
    When I close the document
    Then the document archive should warn me of unsaved changes
    When I keep editing
    And I discard the document's changes
    Then the document's title should be "receipt-netting"


using System;
using System.Linq;
using System.Threading.Tasks;
using ShopTARpe25.Core.Domain;
using ShopTARpe25.Core.ServiceInterface;
using Xunit;

namespace LibraryTest
{
    public class LibraryTests : TestBase
    {
        // X1 - Raamatu lisamine
        [Fact]
        public async Task X1_AddBook_BookIsSavedAndAvailable()
        {
            // Arrange
            var bookService = Svc<IBookServices>();

            var book = new Book
            {
                Title = "Tarkvara testimine",
                Author = "Mari Tamm",
                PublishedYear = 2020
            };

            // Act
            var result = await bookService.Create(book);

            // Assert
            Assert.NotEqual(Guid.Empty, result.Id);
            Assert.True(result.IsAvailable);
            Assert.Equal("Tarkvara testimine", result.Title);
        }

        // X2 - Päring ilmumisaasta järgi
        [Fact]
        public async Task X2_GetBooksByYear_ReturnsCorrectBooks()
        {
            // Arrange
            var bookService = Svc<IBookServices>();

            await bookService.Create(new Book
            {
                Title = "Tarkvara testimine",
                Author = "Mari Tamm",
                PublishedYear = 2020
            });

            await bookService.Create(new Book
            {
                Title = "Andmebaaside alused",
                Author = "Jaan Kask",
                PublishedYear = 2010
            });

            await bookService.Create(new Book
            {
                Title = "Veebirakendused",
                Author = "Liis Saar",
                PublishedYear = 2020
            });

            // Act
            var result = await bookService.GetAll(null, 2020, null);

            // Assert
            Assert.Equal(2, result.Count);
            Assert.Contains(result, x => x.Title == "Tarkvara testimine");
            Assert.Contains(result, x => x.Title == "Veebirakendused");
            Assert.DoesNotContain(result, x => x.Title == "Andmebaaside alused");
        }

        // X3 - Päring pealkirja järgi
        [Fact]
        public async Task X3_GetBooksByTitle_ReturnsCorrectBook()
        {
            // Arrange
            var bookService = Svc<IBookServices>();

            await bookService.Create(new Book
            {
                Title = "Andmebaaside alused",
                Author = "Jaan Kask",
                PublishedYear = 2010
            });

            await bookService.Create(new Book
            {
                Title = "Tarkvara testimine",
                Author = "Mari Tamm",
                PublishedYear = 2020
            });

            // Act
            var result = await bookService.GetAll(
                "Andmebaaside alused", null, null);

            var missing = await bookService.GetAll(
                "Puuduv raamat", null, null);

            // Assert
            Assert.Single(result);
            Assert.Equal("Andmebaaside alused", result[0].Title);
            Assert.Empty(missing);
        }

        // X4 - Aktiivsed laenutused
        [Fact]
        public async Task X4_GetActiveLoans_ReturnsOnlyActiveLoans()
        {
            // Arrange
            var bookService = Svc<IBookServices>();
            var readerService = Svc<IReaderServices>();
            var loanService = Svc<ILoanServices>();

            var reader = await readerService.Create(new Reader
            {
                FullName = "Kati Kask",
                Email = "kati.kask@example.test"
            });

            var bookA = await bookService.Create(new Book
            {
                Title = "Tarkvara testimine",
                Author = "Mari Tamm",
                PublishedYear = 2020
            });

            var bookB = await bookService.Create(new Book
            {
                Title = "Andmebaaside alused",
                Author = "Jaan Kask",
                PublishedYear = 2010
            });

            var returnedLoan = await loanService.Create(new Loan
            {
                BookId = bookA.Id,
                ReaderId = reader.Id
            });

            await loanService.ReturnBook(returnedLoan.Id);

            var activeLoan = await loanService.Create(new Loan
            {
                BookId = bookB.Id,
                ReaderId = reader.Id
            });

            // Act
            var result = await loanService.GetAll();

            var activeLoans = result
                .Where(x => x.ReturnDate == null)
                .ToList();

            // Assert
            Assert.Single(activeLoans);
            Assert.Equal(activeLoan.Id, activeLoans[0].Id);
            Assert.DoesNotContain(activeLoans,
                x => x.Id == returnedLoan.Id);
        }

        // X5 - Pealkirja muutmine
        [Fact]
        public async Task X5_UpdateBook_ChangesTitle()
        {
            // Arrange
            var bookService = Svc<IBookServices>();

            var book = await bookService.Create(new Book
            {
                Title = "Tarkvara testimine",
                Author = "Mari Tamm",
                PublishedYear = 2020
            });

            book.Title = "Uus pealkiri";

            // Act
            var result = await bookService.Update(book);

            // Assert
            Assert.NotNull(result);
            Assert.Equal("Uus pealkiri", result.Title);
        }

        // X6 - Raamatu tagastamine
        [Fact]
        public async Task X6_ReturnBook_BookBecomesAvailable()
        {
            // Arrange
            var bookService = Svc<IBookServices>();
            var readerService = Svc<IReaderServices>();
            var loanService = Svc<ILoanServices>();

            var reader = await readerService.Create(new Reader
            {
                FullName = "Kati Kask",
                Email = "kati.kask@example.test"
            });

            var book = await bookService.Create(new Book
            {
                Title = "Andmebaaside alused",
                Author = "Jaan Kask",
                PublishedYear = 2010
            });

            var loan = await loanService.Create(new Loan
            {
                BookId = book.Id,
                ReaderId = reader.Id
            });

            // Act
            var result = await loanService.ReturnBook(loan.Id);

            var returnedLoan = await loanService.GetById(loan.Id);
            var books = await bookService.GetAll(null, null, null);
            var returnedBook = books.First(x => x.Id == book.Id);

            // Assert
            Assert.True(result);
            Assert.NotNull(returnedLoan);
            Assert.NotNull(returnedLoan.ReturnDate);
            Assert.True(returnedBook.IsAvailable);
        }

        // X7 - Lugeja lisamine
        [Fact]
        public async Task X7_AddReader_ReaderIsSavedAndFindable()
        {
            // Arrange
            var readerService = Svc<IReaderServices>();

            var reader = new Reader
            {
                FullName = "Kati Kask",
                Email = "kati.kask@example.test"
            };

            // Act
            var result = await readerService.Create(reader);
            var found = await readerService.GetById(result.Id);

            // Assert
            Assert.NotEqual(Guid.Empty, result.Id);
            Assert.NotNull(found);
            Assert.Equal("Kati Kask", found.FullName);
            Assert.Equal("kati.kask@example.test", found.Email);
        }

        // X8 - Raamatu kustutamine
        [Fact]
        public async Task X8_DeleteBook_ChecksActiveLoan()
        {
            // Arrange
            var bookService = Svc<IBookServices>();
            var readerService = Svc<IReaderServices>();
            var loanService = Svc<ILoanServices>();

            var reader = await readerService.Create(new Reader
            {
                FullName = "Kati Kask",
                Email = "kati.kask@example.test"
            });

            var borrowedBook = await bookService.Create(new Book
            {
                Title = "Andmebaaside alused",
                Author = "Jaan Kask",
                PublishedYear = 2010
            });

            var freeBook = await bookService.Create(new Book
            {
                Title = "Tarkvara testimine",
                Author = "Mari Tamm",
                PublishedYear = 2020
            });

            await loanService.Create(new Loan
            {
                BookId = borrowedBook.Id,
                ReaderId = reader.Id
            });

            // Act
            var borrowedBookDeleted =
                await bookService.Delete(borrowedBook.Id);

            var freeBookDeleted =
                await bookService.Delete(freeBook.Id);

            // Assert
            Assert.False(borrowedBookDeleted);
            Assert.True(freeBookDeleted);
        }
    }
}

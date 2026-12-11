using Microsoft.EntityFrameworkCore;
using ShopTARpe25.Core.Domain;
using ShopTARpe25.Core.ServiceInterface;
using ShopTARpe25.Data;

namespace ShopTARpe25.ApplicationServices.Services
{
    public class BookServices : IBookServices
    {
        private readonly ShopTARpe25Context _context;

        public BookServices(ShopTARpe25Context context)
        {
            _context = context;
        }

        // Lisab uue raamatu
        public async Task<Book> Create(Book book)
        {
            book.Id = Guid.NewGuid();
            book.IsAvailable = true;

            await _context.Books.AddAsync(book);
            await _context.SaveChangesAsync();

            return book;
        }

        // Otsib raamatuid filtrite järgi
        public async Task<List<Book>> GetAll(
            string? title, int? year, bool? isAvailable)
        {
            var query = _context.Books.AsQueryable();

            if (!string.IsNullOrEmpty(title))
            {
                query = query.Where(x => x.Title.Contains(title));
            }

            if (year.HasValue)
            {
                query = query.Where(x => x.PublishedYear == year.Value);
            }

            if (isAvailable.HasValue)
            {
                query = query.Where(x => x.IsAvailable == isAvailable.Value);
            }

            return await query.OrderBy(x => x.Title).ToListAsync();
        }

        // Muudab raamatu andmeid
        public async Task<Book?> Update(Book book)
        {
            var domain = await _context.Books
                .FirstOrDefaultAsync(x => x.Id == book.Id);

            if (domain == null)
            {
                return null;
            }

            domain.Title = book.Title;
            domain.Author = book.Author;
            domain.PublishedYear = book.PublishedYear;

            await _context.SaveChangesAsync();

            return domain;
        }

        // Kustutab raamatu, kui sellel pole aktiivset laenutust
        public async Task<bool> Delete(Guid id)
        {
            var book = await _context.Books
                .FirstOrDefaultAsync(x => x.Id == id);

            if (book == null)
            {
                return false;
            }

            var hasActiveLoan = await _context.Loans
                .AnyAsync(x => x.BookId == id && x.ReturnDate == null);

            if (hasActiveLoan)
            {
                return false;
            }

            _context.Books.Remove(book);
            await _context.SaveChangesAsync();

            return true;
        }
    }
}